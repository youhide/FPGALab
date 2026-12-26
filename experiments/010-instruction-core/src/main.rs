// Independent software interpreter and complete-state oracle.
const WORDS: usize = 4096;
const ROM: [u16; 18] = [
    0x6800, 0x1c00, 0x3e00, 0x3d00, 0x2c00, 0x4001, 0x4403, 0x9000, 0x1c00, 0x5d00, 0x2c00, 0x4001,
    0x4401, 0x6800, 0x7810, 0x4407, 0x9000, 0x8000,
];
#[derive(Clone)]
struct Cpu {
    frame: u32,
    pc: u32,
    r: [u32; 4],
    timer: u32,
    flags: u32,
    ram: Vec<u32>,
}
impl Cpu {
    fn new() -> Self {
        Self {
            frame: 0,
            pc: 0,
            r: [0; 4],
            timer: 0,
            flags: 0,
            ram: (0..WORDS)
                .map(|i| (i as u32).wrapping_mul(0x9e3779b9))
                .collect(),
        }
    }
    fn set(&mut self, d: usize, v: u32) {
        self.r[d] = v;
        self.flags = u32::from(v == 0);
    }
    fn frame(&mut self, input: u8) {
        for _ in 0..31 {
            let ins = ROM[self.pc as usize];
            let d = ((ins >> 10) & 3) as usize;
            let s = ((ins >> 8) & 3) as usize;
            let imm = u32::from(ins & 255);
            let addr = (self.r[s].wrapping_add(imm) & 4095) as usize;
            self.pc += 1;
            self.timer = self.timer.wrapping_add(1);
            match ins >> 12 {
                1 => self.set(d, self.ram[addr]),
                2 => self.ram[addr] = self.r[d],
                3 => self.set(d, self.r[d].wrapping_add(self.r[s])),
                4 => self.set(d, self.r[d].wrapping_add(imm)),
                5 => self.set(d, self.r[d] ^ self.r[s]),
                6 => self.set(d, u32::from(input)),
                7 => {
                    if self.r[d] != 0 {
                        self.pc = imm;
                    }
                }
                8 => self.pc = imm,
                9 => {
                    self.frame += 1;
                    return;
                }
                _ => panic!("invalid instruction"),
            }
        }
        panic!("no frame boundary");
    }
    fn checkpoint(&self) -> String {
        [
            self.frame, self.pc, self.r[0], self.r[1], self.r[2], self.r[3], self.timer, self.flags,
        ]
        .iter()
        .rev()
        .map(|v| format!("{v:08x}"))
        .collect()
    }
}
fn emit(t: &[u8], op: u8, a: u8, b: u8, f: usize, p: usize, v: u8, reject: bool) {
    let mut cpu = Cpu::new();
    for input in t {
        cpu.frame(*input);
    }
    println!(
        "{op} {a} {b} {f} {p} {v} {} {}",
        u8::from(reject),
        cpu.checkpoint()
    );
    for word in cpu.ram {
        println!("{word:08x}");
    }
}
fn advance(inputs: &mut Vec<u8>, a: u8, b: u8) {
    inputs.push(a | (b << 2));
    emit(inputs, 1, a, b, 0, 0, 0, false);
}
fn correct(inputs: &mut [u8], f: usize, p: usize, v: u8) {
    let reject = f >= inputs.len() || inputs.len() - f > 4;
    if !reject {
        inputs[f] = (inputs[f] & !(3 << (p * 2))) | (v << (p * 2));
    }
    emit(inputs, 2, 0, 0, f, p, v, reject);
}
fn main() {
    let mut inputs = Vec::new();
    emit(&inputs, 0, 0, 0, 0, 0, 0, false);
    correct(&mut inputs, 0, 0, 1);
    for n in 0..4 {
        advance(&mut inputs, n, (n + 1) % 4);
    }
    correct(&mut inputs, 0, 0, 3);
    correct(&mut inputs, 1, 1, 0);
    advance(&mut inputs, 0, 0);
    correct(&mut inputs, 0, 1, 1);
    let mut seed = 0x173e58afu32;
    for n in 0..32 {
        seed ^= seed << 13;
        seed ^= seed >> 17;
        seed ^= seed << 5;
        let a = if n % 7 == 0 { 0 } else { (seed & 3) as u8 };
        let b = if n % 7 == 0 {
            0
        } else {
            ((seed >> 2) & 3) as u8
        };
        advance(&mut inputs, a, b);
        let f = inputs.len() - 1 - ((seed >> 4) & 3) as usize;
        correct(
            &mut inputs,
            f,
            ((seed >> 6) & 1) as usize,
            ((seed >> 7) & 3) as u8,
        );
    }
    let f = inputs.len();
    correct(&mut inputs, f, 0, 1);
}
