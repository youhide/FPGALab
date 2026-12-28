// Independent instruction-level model and deterministic bus fixtures.
// No external ROM, emulator or CPU-core implementation is imported.
use std::io::{self, Write};

#[derive(Clone, Copy)]
struct State {
    a: u16, x: u16, y: u16, s: u16, d: u16, pc: u16,
    dbr: u8, pbr: u8, p: u8, e: bool, waiting:bool, stopped:bool,
}
#[derive(Clone, Copy)]
struct Event { addr: u32, write: bool, byte: u8 }
impl State {
    fn pack(self) -> u128 {
        u128::from(self.a) | (u128::from(self.x) << 16) |
        (u128::from(self.y) << 32) | (u128::from(self.s) << 48) |
        (u128::from(self.d) << 64) | (u128::from(self.pc) << 80) |
        (u128::from(self.dbr) << 96) | (u128::from(self.pbr) << 104) |
        (u128::from(self.p) << 112) | (u128::from(self.e) << 120) |
        (u128::from(self.waiting)<<121) | (u128::from(self.stopped)<<122)
    }
    fn flag(&self, mask: u8) -> bool { self.p & mask != 0 }
    fn set(&mut self, mask: u8, v: bool) {
        if v { self.p |= mask; } else { self.p &= !mask; }
    }
    fn nz(&mut self, v: u16, mask: u16) {
        self.set(0x80, v & ((mask >> 1) + 1) != 0);
        self.set(2, v & mask == 0);
    }
    fn normalize(&mut self) {
        if self.e { self.p |= 0x30; self.s = 0x100 | (self.s & 0xff); }
        if self.flag(0x10) { self.x &= 0xff; self.y &= 0xff; }
    }
    fn byte(&mut self, trace: &mut Vec<Event>, v: u8) -> u16 {
        trace.push(Event { addr: (u32::from(self.pbr) << 16) | u32::from(self.pc), write: false, byte: v });
        self.pc = self.pc.wrapping_add(1);
        u16::from(v)
    }
    fn stack_offset(&self, increment: bool) -> u16 {
        let next=if increment { self.s.wrapping_add(1) } else { self.s.wrapping_sub(1) };
        if self.e { 0x100 | (next & 255) } else { next }
    }
    fn push(&mut self, trace:&mut Vec<Event>, v:u8) {
        trace.push(Event{addr:u32::from(self.s),write:true,byte:v});
        self.s=self.stack_offset(false);
    }
    fn pull(&mut self, trace:&mut Vec<Event>, v:u8) -> u8 {
        self.s=self.stack_offset(true);
        trace.push(Event{addr:u32::from(self.s),write:false,byte:v});
        v
    }
    fn push_word(&mut self, trace:&mut Vec<Event>, v:u16) {
        self.push(trace,(v>>8) as u8);self.push(trace,v as u8);
    }
    fn push_extended_word(&mut self, trace:&mut Vec<Event>, value:u16) {
        for byte in [(value>>8) as u8,value as u8] {
            trace.push(Event{addr:u32::from(self.s),write:true,byte});
            self.s=self.s.wrapping_sub(1);
        }
        if self.e{self.s=0x100|(self.s&255);}
    }
    fn pull_extended_word(&mut self, trace:&mut Vec<Event>, data:[u8;2])->u16 {
        for byte in data{
            self.s=self.s.wrapping_add(1);
            trace.push(Event{addr:u32::from(self.s),write:false,byte});
        }
        if self.e{self.s=0x100|(self.s&255);}
        u16::from_le_bytes(data)
    }
    fn set_a(&mut self, v: u16, mask: u16) {
        self.a = (self.a & !mask) | (v & mask);
        self.nz(v, mask);
    }
    // Independent signed-digit reference: subtraction uses a borrow,
    // not a complemented operand, and addition uses a decimal carry.
    fn decimal(&mut self, operand:u16, mask:u16, subtract:bool) {
        let width=if mask==255{2}else{4};
        let mut carry=i32::from(if subtract{!self.flag(1)}else{self.flag(1)});
        let mut result=0i32;
        let mut overflow=false;
        let mut place=1;
        for n in 0..width {
            let left=(i32::from(self.a)/place)%16;
            let right=(i32::from(operand)/place)%16;
            let raw=if subtract{left-right-carry}else{left+right+carry};
            if n==width-1 {
                let ls=left>=8;let rs=right>=8;
                let raw_sign=raw.rem_euclid(16)>=8;
                overflow=(if subtract{ls!=rs}else{ls==rs})&&ls!=raw_sign;
            }
            let corrected=if subtract {
                carry=i32::from(raw<0);raw-if carry==1{6}else{0}
            }else{
                let v=raw+if raw>9{6}else{0};carry=i32::from(v>15);v
            };
            result+=corrected.rem_euclid(16)*place;
            place*=16;
        }
        self.set(1,if subtract{carry==0}else{carry==1});
        self.set(0x40,overflow);self.set_a(result as u16,mask);
    }
    fn interrupt(&mut self, trace:&mut Vec<Event>, vector:u16, software:bool, data:[u8;2]) {
        // Independent byte-stack construction using the architecture state.
        if !self.e { self.push(trace,self.pbr); }
        self.push_word(trace,self.pc);
        let status=if self.e { if software {self.p|0x30} else {(self.p|0x20)&!0x10} } else {self.p};
        self.push(trace,status);
        self.p=(self.p&!8)|4;
        self.pbr=0;
        trace.push(Event {addr:u32::from(vector),write:false,byte:data[0]});
        trace.push(Event {addr:u32::from(vector)+1,write:false,byte:data[1]});
        self.pc=u16::from_le_bytes(data);
    }
    fn run(mut self, op: u8, args: [u8; 3], data: [u8; 2], irq:bool,nmi:bool) -> (Self, bool, Vec<Event>,u8) {
        let mut trace = Vec::new();
        if self.stopped||(self.waiting&&!irq&&!nmi){return (self,false,trace,0);}
        self.waiting=false;
        if nmi || (irq && !self.flag(4)) {
            let vector=match (self.e,nmi) {(true,true)=>0xfffa,(false,true)=>0xffea,
                (true,false)=>0xfffe,(false,false)=>0xffee};
            self.interrupt(&mut trace,vector,false,data);
            return (self,false,trace,if nmi {2} else {1});
        }
        // For the shared ALU matrix, the independent model first
        // derives the complete successful/failed LDA bus trace using
        // the previously validated address rules. It then evaluates
        // arithmetic from the original accumulator and status, never
        // using the load's flags or its accumulator update.
        let modes=[1,3,5,7,13,15,17,18,19,21,23,25,29,31];
        let family=op>>5;
        if matches!(family,0|1|2|3|6|7)&&modes.contains(&(op&31)){
            let (mut end,fault,mut events,accepted)=self.run(0xa0|(op&31),args,data,false,false);
            events[0].byte=op;
            end.a=self.a;end.p=self.p;
            if !fault {
                let mask=if self.flag(0x20){255}else{65535};
                let lhs=self.a&mask;
                let rhs=u16::from_le_bytes(data)&mask;
                let sign=(mask>>1)+1;
                match family {
                    0=>end.set_a(lhs|rhs,mask),
                    1=>end.set_a(lhs&rhs,mask),
                    2=>end.set_a(lhs^rhs,mask),
                    3|7=>{
                        if self.flag(8){end.decimal(rhs,mask,family==7);}
                        else{
                            let signed=|v:u16| if v&sign!=0{i32::from(v)-i32::from(mask)-1}else{i32::from(v)};
                            let carry=i32::from(self.flag(1));
                            let add=family==3;
                            let wide=if add{i32::from(lhs)+i32::from(rhs)+carry}
                                else{i32::from(lhs)-i32::from(rhs)-(1-carry)};
                            let signed_wide=if add{signed(lhs)+signed(rhs)+carry}
                                else{signed(lhs)-signed(rhs)-(1-carry)};
                            end.set(1,if add{wide>i32::from(mask)}else{wide>=0});
                            end.set(0x40,signed_wide < -i32::from(sign)||signed_wide>=i32::from(sign));
                            end.set_a(wide as u16&mask,mask);
                        }
                    }
                    6=>{end.set(1,lhs>=rhs);end.nz(lhs.wrapping_sub(rhs),mask);}
                    _=>unreachable!(),
                }
            }
            return (end,fault,events,accepted);
        }
        // Read-modify-write and status-only memory forms independently
        // select an existing validated load mode. For index compares,
        // adjust that read's width to X, not M, and discard its flags.
        let rmw=matches!(op,0x06|0x16|0x0e|0x1e|0x26|0x36|0x2e|0x3e|
            0x46|0x56|0x4e|0x5e|0x66|0x76|0x6e|0x7e|
            0xc6|0xd6|0xce|0xde|0xe6|0xf6|0xee|0xfe|0x04|0x0c|0x14|0x1c);
        let bitmem=matches!(op,0x24|0x34|0x2c|0x3c);
        let indexcmp=matches!(op,0xc4|0xcc|0xe4|0xec);
        let accshift=matches!(op,0x0a|0x2a|0x4a|0x6a);
        if rmw||bitmem||indexcmp||accshift{
            let mut end=self;
            let mut events=Vec::new();
            let mut fault=false;
            let mask=if self.flag(if indexcmp{0x10}else{0x20}){255}else{65535};
            let mut operand=self.a&mask;
            let mut target=0; let mut target_hi=0;
            if accshift{end.byte(&mut events,op);}
            else{
                let load=match op{
                    0x04|0x14|0x24|0xc4|0xe4=>0xa5,
                    0x0c|0x1c|0x2c|0xcc|0xec=>0xad,
                    0x34=>0xb5,0x3c=>0xbd,
                    _=>match op&31{6=>0xa5,22=>0xb5,14=>0xad,_=>0xbd},
                };
                let mut temp=self;
                if indexcmp{temp.set(0x20,temp.flag(0x10));}
                let (fetched,failed,mut bus,_)=temp.run(load,args,data,false,false);
                bus[0].byte=op;
                end.pc=fetched.pc;
                operand=u16::from_le_bytes(data)&mask;
                fault=failed;
                if !fault{
                    let position=bus.len()-if mask==255{1}else{2};
                    target=bus[position].addr; if mask==65535{target_hi=bus[position+1].addr;}
                }
                events=bus;
            }
            if !fault{
                if bitmem{
                    end.set(2,self.a&operand&mask==0);
                    end.set(0x80,operand&((mask>>1)+1)!=0);
                    end.set(0x40,operand&((mask>>2)+1)!=0);
                }else if indexcmp{
                    let lhs=if matches!(op,0xe4|0xec){self.x}else{self.y};
                    end.set(1,lhs>=operand);
                    end.nz(lhs.wrapping_sub(operand),mask);
                }else{
                    let sign=(mask>>1)+1;
                    let result=match op{
                        0x04|0x0c=>operand|self.a,
                        0x14|0x1c=>operand&!self.a,
                        _=>match op>>5{
                            0=>{end.set(1,operand&sign!=0);operand.wrapping_mul(2)}
                            1=>{end.set(1,operand&sign!=0);operand.wrapping_mul(2)+u16::from(self.flag(1))}
                            2=>{end.set(1,operand&1!=0);operand/2}
                            3=>{end.set(1,operand&1!=0);operand/2+if self.flag(1){sign}else{0}}
                            6=>operand.wrapping_sub(1),
                            7=>operand.wrapping_add(1),
                            _=>unreachable!(),
                        },
                    }&mask;
                    if matches!(op,0x04|0x0c|0x14|0x1c){end.set(2,self.a&operand&mask==0);}
                    else{end.nz(result,mask);}
                    if accshift{end.a=(self.a&!mask)|result;}
                    else{
                        // Abstract full-width read before writeback;
                        // high byte first for the 16-bit RMW result.
                        if mask==65535{events.push(Event{addr:target_hi,write:true,byte:(result>>8) as u8});}
                        events.push(Event{addr:target,write:true,byte:result as u8});
                    }
                }
            }
            return (end,fault,events,0);
        }
        self.byte(&mut trace, op);
        let amask = if self.flag(0x20) { 0xff } else { 0xffff };
        let imask = if self.flag(0x10) { 0xff } else { 0xffff };
        let mut fault = false;
        match op {
            0xcb=>self.waiting=true,
            0xdb=>self.stopped=true,
            0x42=>{self.byte(&mut trace,args[0]);}
            0x44|0x54=>{
                {
                    let dst=self.byte(&mut trace,args[0]) as u8;
                    let src=self.byte(&mut trace,args[1]) as u8;
                    trace.push(Event{addr:u32::from(src)*65536+u32::from(self.x),write:false,byte:data[0]});
                    trace.push(Event{addr:u32::from(dst)*65536+u32::from(self.y),write:true,byte:data[0]});
                    self.dbr=dst;
                    if op==0x54{self.x=self.x.wrapping_add(1);self.y=self.y.wrapping_add(1);}
                    else{self.x=self.x.wrapping_sub(1);self.y=self.y.wrapping_sub(1);}
                    if self.flag(0x10){self.x&=255;self.y&=255;}
                    if self.a!=0{self.pc=self.pc.wrapping_sub(3);}
                    self.a=self.a.wrapping_sub(1);
                }
            }
            0x00|0x02 => {
                self.byte(&mut trace,args[0]);
                let vector=match (self.e,op) {(true,0x00)=>0xfffe,(false,0x00)=>0xffe6,
                    (true,_)=>0xfff4,(false,_)=>0xffe4};
                self.interrupt(&mut trace,vector,true,data);
            }
            0x40 => {
                self.p=self.pull(&mut trace,data[0]);self.normalize();
                let low=self.pull(&mut trace,data[1]);
                let high=self.pull(&mut trace,args[1]);
                if !self.e {self.pbr=self.pull(&mut trace,args[2]);}
                self.pc=u16::from_le_bytes([low,high]);
            }
            0x0b => self.push_extended_word(&mut trace,self.d),
            0x2b => {self.d=self.pull_extended_word(&mut trace,data);self.nz(self.d,65535);}
            0x4b => self.push(&mut trace,self.pbr),
            0x8b => self.push(&mut trace,self.dbr),
            0xab => {
                self.s=self.s.wrapping_add(1);
                trace.push(Event{addr:u32::from(self.s),write:false,byte:data[0]});
                if self.e{self.s=0x100|(self.s&255);}
                self.dbr=data[0];self.nz(u16::from(self.dbr),255);
            }
            0x62|0x82|0xf4 => {
                let lo=self.byte(&mut trace,args[0]);let hi=self.byte(&mut trace,args[1]);
                let val=(hi<<8)|lo;
                if op==0xf4{self.push_extended_word(&mut trace,val);}
                else{
                    let target=self.pc.wrapping_add(val);
                    if op==0x82{self.pc=target;}
                    else{self.push_extended_word(&mut trace,target);}
                }
            }
            0xd4 => {
                let arg=self.byte(&mut trace,args[0]);
                let address=self.d.wrapping_add(arg);
                for (i,byte) in data.iter().enumerate(){
                    trace.push(Event{addr:u32::from(address.wrapping_add(i as u16)),write:false,byte:*byte});
                }
                self.push_extended_word(&mut trace,u16::from_le_bytes(data));
            }
            0x6c|0x7c|0xdc|0xfc => {
                let lo=self.byte(&mut trace,args[0]);
                if op==0xfc{self.push_extended_word(&mut trace,self.pc);}
                let hi=self.byte(&mut trace,args[1]);
                let indexed=matches!(op,0x7c|0xfc);
                let address=(hi<<8|lo).wrapping_add(if indexed{self.x}else{0});
                let bank=if indexed{u32::from(self.pbr)*65536}else{0};
                for (i,byte) in data.iter().enumerate(){
                    trace.push(Event{addr:bank+u32::from(address.wrapping_add(i as u16)),write:false,byte:*byte});
                }
                if op==0xdc {
                    trace.push(Event{addr:u32::from(address.wrapping_add(2)),write:false,byte:args[2]});
                    self.pbr=args[2];
                }
                self.pc=u16::from_le_bytes(data);
            }
            0x18 => self.set(1, false),
            0x38 => self.set(1, true),
            0xd8 => self.set(8, false),
            0xf8 => self.set(8, true),
            0xb8 => self.set(0x40, false),
            0x58 => self.set(4, false),
            0x78 => self.set(4, true),
            0xfb => { let old = self.e; self.e = self.flag(1); self.set(1, old); self.normalize(); }
            0xe8 | 0xca => {
                self.x = if op == 0xe8 { self.x.wrapping_add(1) } else { self.x.wrapping_sub(1) } & imask;
                self.nz(self.x, imask);
            }
            0xc8 | 0x88 => {
                self.y = if op == 0xc8 { self.y.wrapping_add(1) } else { self.y.wrapping_sub(1) } & imask;
                self.nz(self.y, imask);
            }
            0xaa | 0xa8 | 0xba | 0xbb | 0x9b => {
                let v=match op {0xaa|0xa8=>self.a,0xba=>self.s,0xbb=>self.y,_=>self.x}&imask;
                if matches!(op,0xaa|0xba|0xbb){self.x=v;}else{self.y=v;}
                self.nz(v,imask);
            }
            0x8a | 0x98 => self.set_a(if op==0x8a{self.x}else{self.y},amask),
            0x9a | 0x1b => {
                let v=if op==0x9a{self.x}else{self.a};
                self.s=if self.e{0x100|(v&255)}else{v};
            }
            0x3b | 0x7b => {
                self.a=if op==0x3b{self.s}else{self.d};
                self.nz(self.a,0xffff);
            }
            0x5b => {self.d=self.a;self.nz(self.d,0xffff);}
            0xeb => {self.a=self.a.rotate_left(8);self.nz(self.a,255);}
            0x1a | 0x3a => {
                let v=if op==0x1a{self.a.wrapping_add(1)}else{self.a.wrapping_sub(1)};
                self.set_a(v,amask);
            }
            0x48 | 0xda | 0x5a | 0x08 => {
                let (v,mask)=match op {0x48=>(self.a,amask),0xda=>(self.x,imask),
                    0x5a=>(self.y,imask),_=>(u16::from(self.p),255)};
                if mask>255 {self.push_word(&mut trace,v);} else {self.push(&mut trace,v as u8);}
            }
            0x68 | 0xfa | 0x7a | 0x28 => {
                let mask=match op {0x68=>amask,0xfa|0x7a=>imask,_=>255};
                let mut v=u16::from(self.pull(&mut trace,data[0]));
                if mask>255 {v|=u16::from(self.pull(&mut trace,data[1]))<<8;}
                match op {
                    0x68=>self.set_a(v,mask),
                    0xfa=>{self.x=v;self.nz(v,mask);}
                    0x7a=>{self.y=v;self.nz(v,mask);}
                    _=>{self.p=v as u8;self.normalize();}
                }
            }
            0x20 => {
                let lo=self.byte(&mut trace,args[0]);let hi=self.byte(&mut trace,args[1]);
                self.push_word(&mut trace,self.pc.wrapping_sub(1));
                self.pc=(hi<<8)|lo;
            }
            0x22 => {
                let lo=self.byte(&mut trace,args[0]);let hi=self.byte(&mut trace,args[1]);
                trace.push(Event{addr:u32::from(self.s),write:true,byte:self.pbr});
                self.s=self.s.wrapping_sub(1);
                let bank=self.byte(&mut trace,args[2]) as u8;
                for byte in self.pc.wrapping_sub(1).to_be_bytes(){
                    trace.push(Event{addr:u32::from(self.s),write:true,byte});
                    self.s=self.s.wrapping_sub(1);
                }
                if self.e{self.s=0x100|(self.s&255);}
                self.pbr=bank;self.pc=(hi<<8)|lo;
            }
            0x60|0x6b => {
                if op==0x6b {
                    for byte in [data[0],data[1],args[2]]{
                        self.s=self.s.wrapping_add(1);
                        trace.push(Event{addr:u32::from(self.s),write:false,byte});
                    }
                    if self.e{self.s=0x100|(self.s&255);}
                    self.pbr=args[2];self.pc=u16::from_le_bytes(data).wrapping_add(1);
                }else{
                    let lo=self.pull(&mut trace,data[0]);let hi=self.pull(&mut trace,data[1]);
                    self.pc=u16::from_le_bytes([lo,hi]).wrapping_add(1);
                }
            }
            0xea => {}
            0xc2 | 0xe2 => {
                let v = self.byte(&mut trace, args[0]) as u8;
                self.p = if op == 0xc2 { self.p & !v } else { self.p | v };
                self.normalize();
            }
            0xa9 | 0xa2 | 0xa0 | 0x69 | 0x49 | 0x29 | 0x09 | 0xe9 | 0xc9 | 0xe0 | 0xc0 | 0x89 => {
                let mask = if matches!(op,0xa2|0xa0|0xe0|0xc0) { imask } else { amask };
                let mut v = self.byte(&mut trace, args[0]);
                if mask > 255 { v |= self.byte(&mut trace, args[1]) << 8; }
                match op {
                    0xa9 => self.set_a(v, mask),
                    0xa2 => { self.x = v; self.nz(v, mask); }
                    0xa0 => { self.y = v; self.nz(v, mask); }
                    0x49 => self.set_a(self.a ^ v, mask),
                    0x29 => self.set_a(self.a & v, mask),
                    0x09 => self.set_a(self.a | v, mask),
                    0xe9 => {
                        if self.flag(8) { self.decimal(v,mask,true); }
                        else {
                            let lhs=i32::from(self.a & mask);
                            let rhs=i32::from(v);
                            let diff=lhs-rhs-i32::from(!self.flag(1));
                            let result=diff as u16 & mask;
                            let sign=(mask>>1)+1;
                            let signed=|q:i32| if q & i32::from(sign)!=0 { q-i32::from(mask)-1 } else {q};
                            let signed_diff=signed(lhs)-signed(rhs)-i32::from(!self.flag(1));
                            self.set(1,diff>=0);
                            self.set(0x40,signed_diff < -i32::from(sign) || signed_diff >= i32::from(sign));
                            self.set_a(result,mask);
                        }
                    }
                    0xc9|0xe0|0xc0 => {
                        let lhs=(match op {0xc9=>self.a,0xe0=>self.x,_=>self.y}) & mask;
                        self.set(1,lhs>=v);
                        self.nz(lhs.wrapping_sub(v),mask);
                    }
                    0x89 => self.set(2,(self.a & v & mask)==0),
                    0x69 => {
                        if self.flag(8) { self.decimal(v,mask,false); }
                        else {
                            let left = self.a & mask;
                            let sum = u32::from(left) + u32::from(v) + u32::from(self.flag(1));
                            let result = sum as u16 & mask;
                            let sign = (mask >> 1) + 1;
                            self.set(1, sum > u32::from(mask));
                            self.set(0x40, (left & sign == v & sign) && (left & sign != result & sign));
                            self.set_a(result, mask);
                        }
                    }
                    _ => unreachable!(),
                }
            }
            0x80 | 0xd0 | 0xf0 | 0x90 | 0xb0 | 0x10 | 0x30 | 0x50 | 0x70 => {
                let offset = self.byte(&mut trace, args[0]) as u8 as i8;
                let take = match op { 0x80 => true, 0xd0 => !self.flag(2), 0xf0 => self.flag(2), 0x90 => !self.flag(1),0xb0=>self.flag(1),0x10=>!self.flag(0x80),0x30=>self.flag(0x80),0x50=>!self.flag(0x40),_=>self.flag(0x40) };
                if take { self.pc = self.pc.wrapping_add_signed(i16::from(offset)); }
            }
            0xb2|0xa1|0xb1|0xa7|0xb7|0xb3|0xa3|
            0x92|0x81|0x91|0x87|0x97|0x93|0x83 => {
                let arg=self.byte(&mut trace,args[0]);
                let stack=matches!(op,0xb3|0x93|0xa3|0x83);
                let direct_stack=matches!(op,0xa3|0x83);
                let long=matches!(op,0xa7|0xb7|0x87|0x97);
                let prex=matches!(op,0xa1|0x81);
                let posty=matches!(op,0xb1|0xb7|0xb3|0x91|0x97|0x93);
                let page=self.e&&!stack&&!long&&self.d%256==0;
                let origin=if stack{self.s}else{self.d};
                let full=u32::from(origin)+u32::from(arg)+if prex{u32::from(self.x)}else{0};
                let base=if page{u32::from(origin/256)*256+full%256}else{full%65536};
                let rejected=self.e&&prex&&self.d%256!=0&&base%256==255;
                if rejected { fault=true; }
                else {
                    let addr=if direct_stack{base}else{
                        let pointer=[args[1],args[2],data[0]^args[0]];
                        for (i,v) in pointer.iter().enumerate().take(if long{3}else{2}){
                            let loc=if page{base/256*256+(base+i as u32)%256}else{(base+i as u32)%65536};
                            trace.push(Event{addr:loc,write:false,byte:*v});
                        }
                        let bank=if long{pointer[2]}else{self.dbr};
                        let target=u32::from(bank)*65536+u32::from(u16::from_le_bytes([pointer[0],pointer[1]]));
                        (target+if posty{u32::from(self.y)}else{0})%0x1000000
                    };
                    let store=matches!(op,0x92|0x81|0x91|0x87|0x97|0x93|0x83);
                    let modulus=if direct_stack{65536}else{0x1000000};
                    for (i,v) in data.iter().enumerate().take(if amask==255{1}else{2}){
                        trace.push(Event{addr:(addr+i as u32)%modulus,write:store,
                            byte:if store{(self.a>>(i*8)) as u8}else{*v}});
                    }
                    if !store{self.set_a(u16::from_le_bytes(data),amask);}
                }
            }
            // Separate addressing and register selection tables in the
            // reference model, expressed as a mathematical effective address.
            0xa5|0xb5|0x85|0x95|0xa6|0xb6|0xa4|0xb4|
            0x86|0x96|0x84|0x94|0x64|0x74|0xbd|0xb9|
            0x9d|0x99|0xbf|0x9f|0xae|0xbe|0xac|0xbc|
            0x8e|0x8c|0x9c|0x9e => {
                enum Reg { A, X, Y, Zero }
                let (reg,store)=match op {
                    0xa6|0xb6|0xae|0xbe=>(Reg::X,false),
                    0xa4|0xb4|0xac|0xbc=>(Reg::Y,false),
                    0x86|0x96|0x8e=>(Reg::X,true),
                    0x84|0x94|0x8c=>(Reg::Y,true),
                    0x64|0x74|0x9c|0x9e=>(Reg::Zero,true),
                    0x85|0x95|0x9d|0x99|0x9f=>(Reg::A,true),
                    _=>(Reg::A,false),
                };
                let index=match op {
                    0xb5|0x95|0xb4|0x94|0x74|0xbd|0x9d|0xbf|0x9f|0xbc|0x9e=>self.x,
                    0xb6|0x96|0xb9|0x99|0xbe=>self.y,
                    _=>0,
                };
                let first=self.byte(&mut trace,args[0]);
                let direct=matches!(op,0xa5|0xb5|0x85|0x95|0xa6|0xb6|0xa4|0xb4|0x86|0x96|0x84|0x94|0x64|0x74);
                let addr=if direct {
                    let offset=u32::from(self.d)+u32::from(first)+u32::from(index);
                    if self.e && self.d%256==0 {u32::from(self.d)|(offset%256)}
                    else {offset%65536}
                }else{
                    let second=self.byte(&mut trace,args[1]);
                    let bank=if matches!(op,0xbf|0x9f){self.byte(&mut trace,args[2])}
                        else{u16::from(self.dbr)};
                    ((u32::from(bank)*65536+u32::from(second)*256+u32::from(first))+u32::from(index))%0x1000000
                };
                let mask=if matches!(reg,Reg::X|Reg::Y){imask}else{amask};
                let v=match reg{Reg::A=>self.a,Reg::X=>self.x,Reg::Y=>self.y,Reg::Zero=>0};
                let modulus=if direct{65536}else{0x1000000};
                for i in 0..if mask==255{1}else{2}{
                    trace.push(Event{addr:(addr+i as u32)%modulus,write:store,
                        byte:if store{(v>>(i*8)) as u8}else{data[i]}});
                }
                if !store{
                    let v=u16::from_le_bytes(data)&mask;
                    match reg {
                        Reg::A=>self.set_a(v,mask),
                        Reg::X=>{self.x=v;self.nz(v,mask);}
                        Reg::Y=>{self.y=v;self.nz(v,mask);}
                        Reg::Zero=>unreachable!(),
                    }
                }
            }
            0x4c | 0x5c | 0xad | 0x8d | 0xaf | 0x8f => {
                let low = self.byte(&mut trace, args[0]);
                let offset = low | (self.byte(&mut trace, args[1]) << 8);
                let bank = if matches!(op,0x5c|0xaf|0x8f) { self.byte(&mut trace, args[2]) as u8 } else { self.dbr };
                if op == 0x4c || op == 0x5c {
                    self.pc = offset;
                    if op == 0x5c { self.pbr = bank; }
                } else {
                    let addr = (u32::from(bank) << 16) | u32::from(offset);
                    let store = matches!(op,0x8d|0x8f);
                    let n = if amask > 255 { 2 } else { 1 };
                    for i in 0..n {
                        trace.push(Event { addr: (addr + i as u32)%0x1000000, write: store, byte: if store { (self.a >> (i*8)) as u8 } else { data[i] } });
                    }
                    if !store { self.set_a(u16::from_le_bytes(data), amask); }
                }
            }
            _ => fault = true,
        }
        (self, fault, trace,0)
    }
}
fn rng(seed: &mut u64) -> u64 {
    *seed ^= *seed << 13; *seed ^= *seed >> 7; *seed ^= *seed << 17; *seed
}
fn main() -> io::Result<()> {
    let mut seed = 0xeafc_12d4_b517_93a1;
    if std::env::args().any(|x|x=="--moves") {
        let mut out=io::BufWriter::new(io::stdout().lock());
        let ops=[0x44,0x54,0xab];
        const COUNT:usize=24_576;
        writeln!(out,"{COUNT}")?;
        for i in 0..COUNT {
            let mut rand=||rng(&mut seed);
            let op=ops[i%3];let mode=(i/3)%8;let edge=(i/24)%8;
            let mut state=State{a:rand() as u16,x:rand() as u16,y:rand() as u16,s:rand() as u16,d:rand() as u16,
                pc:rand() as u16,pbr:rand() as u8,dbr:rand() as u8,p:rand() as u8,e:mode&4!=0,waiting:false,stopped:false};
            state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            let mut arg=[rand() as u8,rand() as u8,rand() as u8];
            let data=[rand() as u8,rand() as u8];
            match edge {
                0=>{state.a=0;state.x=0;state.y=0;state.s=0xffff;arg=[0xff,0,0];}
                1=>{state.a=1;state.x=0xff;state.y=0xff;state.s=0x01ff;arg=[0,0xff,0];}
                2=>{state.a=0xffff;state.x=0xffff;state.y=0xffff;state.s=0x0100;}
                3=>{state.a=0x100;state.x=0x100;state.y=0x100;state.s=0x01fe;state.pc=0xffff;}
                4=>{state.a=0xff;state.x=0;state.y=0xff;state.s=0xffff;state.pc=0xfffe;}
                5=>{state.a=0;state.x=0xff;state.y=0;state.s=0;}
                _=>{}
            }
            state.normalize();
            let (expected,fault,trace,accepted)=state.run(op,arg,data,false,false);
            assert!(!fault);assert_eq!(accepted,0);
            writeln!(out,"{:032x} {:032x} 0 {} 0 0 0",state.pack(),expected.pack(),trace.len())?;
            for ev in trace {writeln!(out,"{:06x} {} {:02x}",ev.addr,u8::from(ev.write),ev.byte)?;}
        }
        return Ok(());
    }
    if std::env::args().any(|x|x=="--address") {
        let mut out=io::BufWriter::new(io::stdout().lock());
        let ops=[0xa5,0x85,0xb5,0x95,0xa6,0x86,0xb6,0x96,
            0xad,0x8d,0xaf,0x8f,0xbd,0x9d,0xbf,0x9f,
            0xa3,0x83,0xb2,0x92,0xa7,0x87,0xa1,0x81,0xb3,0x93,
            0xd4,0xe6,0xee,0xfe,0x65,0xf2];
        const COUNT:usize=65_536;
        writeln!(out,"{COUNT}")?;
        for i in 0..COUNT {
            let mut rand=||rng(&mut seed);
            let op=ops[i%ops.len()];let mode=(i/ops.len())%8;
            let edge=(i/(ops.len()*8))%8;
            let mut state=State{a:rand() as u16,x:rand() as u16,y:rand() as u16,s:rand() as u16,d:rand() as u16,
                pc:rand() as u16,pbr:rand() as u8,dbr:rand() as u8,p:rand() as u8,e:mode&4!=0,waiting:false,stopped:false};
            state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            let mut arg=[rand() as u8,rand() as u8,rand() as u8];
            let data=[rand() as u8,rand() as u8];
            match edge {
                0=>{state.d=0xffff;state.s=0xffff;state.x=0;state.y=0;arg=[0,0xff,0xff];}
                1=>{state.d=0xfffe;state.s=0xfffe;state.x=1;state.y=1;arg=[0,0xff,0xff];}
                2=>{state.d=0xffff;state.s=0xffff;state.x=0;state.y=0;state.dbr=0xff;arg=[0xff,0xff,0xff];}
                3=>{state.d=0xff00;state.s=0xff00;state.x=0;state.y=0;state.dbr=0;arg=[0xff,0xff,0xff];}
                4=>{state.d=0x1201;state.s=0x0100;state.x=1;state.y=1;arg=[0xfd,0xff,0xff];}
                5=>{state.d=0;state.s=0xff80;state.x=0xff;state.y=0xff;arg=[0x7f,0xff,0];}
                6=>{state.d=0xff01;state.s=0xffff;state.x=0xfe;state.y=0xff;arg=[0,0,0];}
                _=>{}
            }
            state.normalize();
            let (expected,fault,trace,accepted)=state.run(op,arg,data,false,false);
            assert_eq!(accepted,0);
            writeln!(out,"{:032x} {:032x} {} {} 0 0 0",state.pack(),expected.pack(),u8::from(fault),trace.len())?;
            for ev in trace {writeln!(out,"{:06x} {} {:02x}",ev.addr,u8::from(ev.write),ev.byte)?;}
        }
        return Ok(());
    }
    if std::env::args().any(|x|x=="--control") {
        let mut out=io::BufWriter::new(io::stdout().lock());
        let ops=[0x22,0x6b,0x6c,0x7c,0xdc,0xfc];
        const COUNT:usize=49_152;
        writeln!(out,"{COUNT}")?;
        for i in 0..COUNT {
            let mut rand=||rng(&mut seed);
            let op=ops[i%6];let mode=(i/6)%8;let edge=(i/48)%8;
            let mut state=State{a:rand() as u16,x:rand() as u16,y:rand() as u16,s:rand() as u16,d:rand() as u16,
                pc:rand() as u16,pbr:rand() as u8,dbr:rand() as u8,p:rand() as u8,e:mode&4!=0,waiting:false,stopped:false};
            state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            state.normalize();
            let mut arg=[rand() as u8,rand() as u8,rand() as u8];
            let data=[rand() as u8,rand() as u8];
            match edge {
                0=>{state.s=if state.e{0x100}else{0};state.pc=0xffff;}
                1=>{state.s=if state.e{0x101}else{1};state.pc=0xfffe;}
                2=>{state.s=if state.e{0x1ff}else{0xffff};state.pc=0xfffd;}
                3=>{state.s=if state.e{0x1fe}else{0xfffe};state.pbr=0;}
                4|5=>{let offset=if matches!(op,0x7c|0xfc){state.x}else{0};
                    let base=if edge==4{0xffffu16}else{0xfffeu16};
                    [arg[0],arg[1]]=base.wrapping_sub(offset).to_le_bytes();}
                6=>{state.pbr=0xff;state.pc=0;}
                _=>{}
            }
            let (expected,fault,trace,accepted)=state.run(op,arg,data,false,false);
            assert!(!fault);assert_eq!(accepted,0);
            writeln!(out,"{:032x} {:032x} 0 {} 0 0 0",state.pack(),expected.pack(),trace.len())?;
            for ev in trace {writeln!(out,"{:06x} {} {:02x}",ev.addr,u8::from(ev.write),ev.byte)?;}
        }
        return Ok(());
    }
    const NEW:[u8;43]=[0xaa,0xa8,0x8a,0x98,0x9b,0xbb,0xba,0x9a,0x1b,0x3b,0x5b,0x7b,0xeb,0x1a,0x3a,0xa5,0xb5,0x85,0x95,0xa6,0xb6,0xa4,0xb4,0x86,0x96,0x84,0x94,0x64,0x74,0xbd,0xb9,0x9d,0x99,0xbf,0x9f,0xae,0xbe,0xac,0xbc,0x8e,0x8c,0x9c,0x9e];
    const INDIRECT:[u8;14]=[0xb2,0xa1,0xb1,0xa7,0xb7,0xb3,0xa3,0x92,0x81,0x91,0x87,0x97,0x93,0x83];
    const RMW:[u8;40]=[0x0a,0x2a,0x4a,0x6a,0x06,0x16,0x0e,0x1e,0x26,0x36,0x2e,0x3e,0x46,0x56,0x4e,0x5e,0x66,0x76,0x6e,0x7e,0xc6,0xd6,0xce,0xde,0xe6,0xf6,0xee,0xfe,0x04,0x0c,0x14,0x1c,0x24,0x34,0x2c,0x3c,0xc4,0xcc,0xe4,0xec];
    const STACK_CTRL:[u8;13]=[0x0b,0x2b,0x4b,0x8b,0xab,0x62,0x82,0xf4,0xd4,0x6c,0x7c,0xdc,0xfc];
    const FINAL:[u8;5]=[0x42,0x44,0x54,0xcb,0xdb];
    let ops = [0x18,0x38,0xd8,0xf8,0xfb,0xe8,0xca,0xc8,0x88,0xea,0xc2,0xe2,0xa9,0xa2,0xa0,0x69,0x49,0x29,0x09,0x80,0xd0,0xf0,0x90,0xb0,0x4c,0x5c,0xad,0x8d,0xaf,0x8f,0x48,0x68,0xda,0xfa,0x5a,0x7a,0x08,0x28,0x20,0x60,0x22,0x6b,0xe9,0xc9,0xe0,0xc0,0x89,0x10,0x30,0x50,0x70,0xb8,0x58,0x78,0x00,0x02,0x40,0x42,0xff];
    let mut out = io::BufWriter::new(io::stdout().lock());
    const MIXED:usize=28_000;
    const EXHAUSTIVE:usize=2*256*256;
    const BOUNDARY:usize=16_000;
    const ADDRESS:usize=43*8*128;
    const INDIRECT_CASES:usize=14*8*128;
    const ALU_CASES:usize=6*14*8*128;
    const RMW_CASES:usize=40*8*128;
    const STACK_CTRL_CASES:usize=13*8*128;
    const FINAL_CASES:usize=5*8*128;
    const PRIOR:usize=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES+RMW_CASES+STACK_CTRL_CASES+FINAL_CASES;
    // Every byte pair and carry, in both ALU families and both E/native
    // 8-bit modes; plus 65,536 full-width vectors with arbitrary nibbles.
    const DECIMAL8:usize=4*2*256*256;
    const DECIMAL16:usize=65_536;
    const N:usize=PRIOR+DECIMAL8+DECIMAL16;
    writeln!(out,"{N}")?;
    let mut faults=0; let mut bus=0;let mut irq_count=0;let mut nmi_count=0;let mut masked_count=0;
    for i in 0..N {
        let mut rand = || rng(&mut seed);
        let mut state=State { a:rand() as u16,x:rand() as u16,y:rand() as u16,s:rand() as u16,d:rand() as u16,
            pc:if i%7==0 {0xffff-(i%3) as u16} else {rand() as u16},
            dbr:rand() as u8,pbr:rand() as u8,p:rand() as u8,e:i%3==0,waiting:false,stopped:false };
        if i%8==0 {state.s=0x0000;}else if i%8==1 {state.s=0xffff;}
        else if i%8==2 {state.s=0x00ff;}else if i%8==3 {state.s=0x0100;}
        state.normalize();
        // Exercise all selected encodings regularly. Force boundary and
        // arithmetic edge operands without changing the reference semantics.
        let mut op=ops[i%ops.len()];
        let mut args=if i%11==0 {[0xff,0xff,0xff]} else {[rand() as u8,rand() as u8,rand() as u8]};
        let mut data=[rand() as u8,rand() as u8];
        let mut irq=false;let mut nmi=false;
        if i>=MIXED && i<MIXED+EXHAUSTIVE {
            let n=i-MIXED;
            op=0xe9;
            state.a=(state.a & 0xff00)|((n>>9) as u16);
            args[0]=(n>>1) as u8;
            state.p=(state.p|0x20)&!0x09 | ((n&1) as u8);
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE && i<MIXED+EXHAUSTIVE+BOUNDARY {
            let n=i-MIXED-EXHAUSTIVE;
            // Balance all combinations of I, E, IRQ, NMI and an
            // interleaved software interrupt/return/ordinary instruction.
            state.e=n&1!=0;
            state.set(4,n&2!=0);
            irq=n&4!=0;nmi=n&8!=0;
            op=match (n>>4)%4 {0=>0xea,1=>0x00,2=>0x02,_=>0x40};
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY && i<MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY;
            op=NEW[n%NEW.len()];
            let mode=(n/NEW.len())%8;
            let edge=(n/(NEW.len()*8))%8;
            // All E/M/X combinations, deterministic page and bank carry
            // cases, all-zero / all-one values and arbitrary registers.
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge {
                0=>{state.d=0x1200;state.x=0xff;state.y=0xff;args=[0xff,0xff,0xff];}
                1=>{state.d=0xfffe;state.x=1;state.y=1;args=[1,0,0];}
                2=>{state.d=0xffff;state.x=0;state.y=0;args=[1,0,0];}
                3=>{state.d=0;state.x=1;state.y=1;args=[0xff,0xff,0xff];state.dbr=0xff;}
                4=>{state.d=0x1201;state.x=0xff;state.y=0xff;args=[0xff,0xff,0x12];}
                5=>{state.a=0xffff;state.x=0xffff;state.y=0xffff;state.s=0xffff;state.d=0xffff;}
                6=>{state.a=0;state.x=0;state.y=0;state.s=0;state.d=0;}
                _=>{}
            }
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS && i<MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY-ADDRESS;
            op=INDIRECT[n%INDIRECT.len()];
            let mode=(n/INDIRECT.len())%8;
            let edge=(n/(INDIRECT.len()*8))%8;
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge {
                0=>{state.d=0x1200;state.x=0;state.y=1;args=[0xff,0xff,0xff];state.dbr=0xff;}
                1=>{state.d=0x1201;state.x=1;state.y=1;args=[0xfd,0xff,0xff];}
                2=>{state.d=0xffff;state.s=0xffff;state.x=0;state.y=0;args=[0,0,0];}
                3=>{state.d=0xfffe;state.s=0xfffe;state.x=0;state.y=1;args=[0,0xff,0xff];}
                4=>{state.d=0x1200;state.x=0xff;state.y=0xff;args=[1,0,0x80];}
                5=>{state.d=0;state.s=0x01ff;state.x=1;state.y=1;args=[0xff,0xff,0xff];}
                6=>{state.a=0xffff;state.x=0xffff;state.y=0xffff;state.d=0xff00;args=[0x80,0xff,0xff];}
                _=>{}
            }
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES && i<MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY-ADDRESS-INDIRECT_CASES;
            let families=[0,1,2,3,6,7];
            let modes=[1,3,5,7,13,15,17,18,19,21,23,25,29,31];
            op=(families[(n/14)%6]<<5)|modes[n%14];
            let mode=(n/84)%8;let edge=(n/(84*8))%8;
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge {
                0=>{state.d=0x1200;state.x=1;state.y=1;args=[0xff,0xff,0xff];state.dbr=0xff;}
                1=>{state.d=0x1201;state.x=1;state.y=1;args=[0xfd,0xff,0xff];}
                2=>{state.d=0xffff;state.s=0xffff;state.x=0;state.y=0;args=[0,0,0];}
                3=>{state.d=0xfffe;state.s=0xfffe;state.x=0;state.y=1;args=[0,0xff,0xff];}
                4=>{state.a=0xffff;state.d=0x1200;state.x=0xff;state.y=0xff;args=[1,0,0x80];}
                5=>{state.a=0;state.d=0;state.s=0x01ff;state.x=1;state.y=1;args=[0xff,0xff,0xff];}
                6=>{state.a=0x8000;state.x=0xffff;state.y=0xffff;state.d=0xff00;args=[0x80,0xff,0xff];}
                _=>{}
            }
            // Explicitly balance binary and decimal modes,
            // and both incoming carry values.
            state.set(8,(n/(84*8*8))%4>=2);
            state.set(1,(n/(84*8*8))%2!=0);
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES && i<MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES+RMW_CASES {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY-ADDRESS-INDIRECT_CASES-ALU_CASES;
            op=RMW[n%RMW.len()];
            let mode=(n/40)%8;let edge=(n/(40*8))%8;
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge {
                0=>{state.d=0x1200;state.x=1;args=[0xff,0xff,0xff];state.dbr=0xff;data=[0xff,0xff];state.a=0xffff;}
                1=>{state.d=0x1201;state.x=1;args=[0xfd,0xff,0xff];data=[0,0];state.a=0;}
                2=>{state.d=0xffff;state.x=0;args=[0,0,0];data=[0x80,0x80];state.a=0x8080;}
                3=>{state.d=0xfffe;state.x=1;args=[0,0xff,0xff];data=[0x7f,0x7f];state.a=0x7f7f;}
                4=>{state.d=0x1200;state.x=0xff;args=[1,0,0x80];data=[1,0x80];state.a=0x8001;}
                5=>{state.d=0;state.x=1;args=[0xff,0xff,0xff];data=[0x80,1];state.a=0x0180;}
                6=>{state.a=0xffff;state.x=0xffff;state.y=0xffff;state.d=0xff00;args=[0x80,0xff,0xff];}
                _=>{}
            }
            state.set(1,(n/(40*8*8))%2!=0);
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES+RMW_CASES && i<MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES+RMW_CASES+STACK_CTRL_CASES {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY-ADDRESS-INDIRECT_CASES-ALU_CASES-RMW_CASES;
            op=STACK_CTRL[n%13];
            let mode=(n/13)%8;let edge=(n/(13*8))%8;
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge{
                0=>{state.s=0x0100;state.d=0x1200;state.pc=0xffff;state.pbr=0;args=[0xff,0xff,0xff];}
                1=>{state.s=0x01ff;state.d=0xffff;state.pc=0xfffe;state.pbr=0;state.x=1;args=[0,0,0];}
                2=>{state.s=0;state.d=0;state.pbr=1;state.x=0;args=[0xff,0xff,0xff];}
                3=>{state.s=0xffff;state.d=0xfffe;state.pbr=0;state.x=0;args=[0xfe,0xff,0xff];}
                4=>{state.s=0x0100;state.d=0x1200;state.pbr=0;state.x=1;args=[0xff,0x12,0];}
                5=>{state.pbr=0;state.s=0x01ff;state.d=0;state.x=0xffff;args=[1,0,0xff];}
                6=>{state.s=0x0101;state.d=0x7fff;state.pc=0;state.pbr=0;args=[0xff,0x7f,0x80];}
                _=>{}
            }
            state.normalize();
        }
        if i>=MIXED+EXHAUSTIVE+BOUNDARY+ADDRESS+INDIRECT_CASES+ALU_CASES+RMW_CASES+STACK_CTRL_CASES && i<PRIOR {
            let n=i-MIXED-EXHAUSTIVE-BOUNDARY-ADDRESS-INDIRECT_CASES-ALU_CASES-RMW_CASES-STACK_CTRL_CASES;
            op=FINAL[n%5];let mode=(n/5)%8;let edge=(n/40)%8;
            state.e=mode&4!=0;state.set(0x20,mode&2!=0);state.set(0x10,mode&1!=0);
            match edge{
                0=>{state.a=0;state.x=0xffff;state.y=0;state.pc=0xffff;args=[0xff,0,0];}
                1=>{state.a=1;state.x=0;state.y=0xffff;state.pc=0xfffe;args=[0,0xff,0];}
                2=>{state.a=0xffff;state.x=0xffff;state.y=0xffff;}
                3=>{state.waiting=true;}
                4=>{state.waiting=true;irq=true;state.set(4,true);}
                5=>{state.waiting=true;irq=true;state.set(4,false);}
                6=>{state.waiting=true;nmi=true;irq=true;}
                _=>{state.stopped=true;irq=true;nmi=true;}
            }
            state.normalize();
        }
        if i>=PRIOR {
            let n=i-PRIOR;
            state.set(8,true);
            if n<DECIMAL8 {
                let variant=n/(2*256*256);
                state.e=variant&2!=0;
                op=if variant&1==0{0x69}else{0xe9};
                state.set(0x20,true);state.set(1,n&1!=0);
                state.a=(state.a&0xff00)|((n>>9)&255) as u16;
                args[0]=(n>>1) as u8;
            }else{
                state.e=false;state.set(0x20,false);
                state.set(1,n&1!=0);
                op=if n&2==0{0x69}else{0xe9};
                // Mix arbitrary digits with packed valid BCD.
                if n&4!=0 {
                    let valid=|v:u16| -> u16 {(0..4).map(|k|(((v>>(4*k))&15)%10)<<(4*k)).sum()};
                    state.a=valid(state.a);
                    let v=valid(u16::from_le_bytes([args[0],args[1]]));
                    [args[0],args[1]]=v.to_le_bytes();
                }
            }
            state.normalize();
        }
        let (expected,fault,trace,accepted)=state.run(op,args,data,irq,nmi);
        if accepted==1{irq_count+=1;}else if accepted==2{nmi_count+=1;}else if irq{masked_count+=1;}
        faults+=usize::from(fault);bus+=trace.len();
        writeln!(out,"{:032x} {:032x} {} {} {} {} {}",state.pack(),expected.pack(),u8::from(fault),trace.len(),u8::from(irq),u8::from(nmi),accepted)?;
        for ev in trace { writeln!(out,"{:06x} {} {:02x}",ev.addr,u8::from(ev.write),ev.byte)?; }
    }
    eprintln!("{N} instruction vectors; {faults} explicit traps; {bus} expected byte transactions; {irq_count} IRQ, {nmi_count} NMI, {masked_count} masked IRQ");
    Ok(())
}
