//! Generate cross-implementation test vectors, not an interactive game client.
use frame_sync::State;
fn main() {
    let mut s = State::default();
    let mut seed = 0x05c3_81deu32;
    let mut saved = s;
    println!("0 0 0 {:032x} {:032x}", 0, s.word());
    // Explicit edge cases before the randomized trace.
    for snapshot in [
        State {
            x: 151,
            y: 60,
            ..State::default()
        },
        State {
            x: 8,
            y: 60,
            east: false,
            ..State::default()
        },
        State {
            y: 0,
            south: false,
            ..State::default()
        },
        State {
            y: 119,
            south: true,
            ..State::default()
        },
        State {
            x: 159,
            left_score: u16::MAX,
            frame: u32::MAX,
            ..State::default()
        },
        State {
            x: 0,
            east: false,
            right_score: u16::MAX,
            ..State::default()
        },
    ] {
        s = snapshot;
        println!("2 0 0 {:032x} {:032x}", s.word(), s.word());
        s.tick([0, 0]);
        println!("1 0 0 {:032x} {:032x}", 0, s.word());
    }
    s = State::default();
    println!("0 0 0 {:032x} {:032x}", 0, s.word());
    for n in 0..10_000 {
        seed ^= seed << 13;
        seed ^= seed >> 17;
        seed ^= seed << 5;
        let input = [(seed & 3) as u8, ((seed >> 2) & 3) as u8];
        if n % 137 == 0 {
            saved = s;
        }
        if n % 257 == 0 {
            s = saved;
            println!("2 0 0 {:032x} {:032x}", saved.word(), s.word());
        }
        if n % 17 == 0 {
            println!("3 {} {} {:032x} {:032x}", input[0], input[1], 0, s.word());
        }
        s.tick(input);
        println!("1 {} {} {:032x} {:032x}", input[0], input[1], 0, s.word());
    }
}
