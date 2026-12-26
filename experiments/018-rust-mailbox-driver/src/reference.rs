// Independent software interpreter and complete-state oracle.
const WORDS: usize = 4096;
const ROM: [u16; 18] = [
    0x6800, 0x1c00, 0x3e00, 0x3d00, 0x2c00, 0x4001, 0x4403, 0x9000, 0x1c00, 0x5d00, 0x2c00, 0x4001,
    0x4401, 0x6800, 0x7810, 0x4407, 0x9000, 0x8000,
];
#[derive(Clone)]
pub struct Cpu {
    frame: u32,
    pc: u32,
    r: [u32; 4],
    timer: u32,
    flags: u32,
    pub ram: Vec<u32>,
}
impl Cpu {
    pub fn new() -> Self {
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
    pub fn frame(&mut self, input: u8) {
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

    pub fn registers(&self) -> [u32; 8] {
        [
            self.frame, self.pc, self.r[0], self.r[1], self.r[2], self.r[3], self.timer, self.flags,
        ]
    }

    pub fn events(&self) -> [bool; 2] {
        [self.r[2] != 0, self.r[3] & 1 != 0]
    }

    pub fn raster(&self) -> Vec<u8> {
        let sx = 16 + (self.r[3] & 127) as i32;
        let sy = 32 + (self.r[1] & 63) as i32;
        let a = (self.timer & 127) as i32;
        let b = (self.r[3] & 127) as i32;
        let mut pixels = Vec::with_capacity(19200);
        for y in 0i32..120 {
            for x in 0i32..160 {
                let mut p = u8::from(x % 16 == 0 || y % 16 == 0);
                if x == 0 || x == 159 || y == 0 || y == 25 || y == 101 || y == 119 {
                    p = 5;
                }
                if (5..12).contains(&y) && x >= 10 && x < 10 + a {
                    p = 2;
                }
                if (15..22).contains(&y) && x >= 10 && x < 10 + b {
                    p = 3;
                }
                if (x - sx).abs() <= 4 && (y - sy).abs() <= 4 {
                    p = 2;
                }
                if (x - sx).abs() <= 1 && (y - sy).abs() <= 1 {
                    p = 4;
                }
                pixels.push(p);
            }
        }
        pixels
    }
}
