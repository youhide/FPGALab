//! Deterministic operation vectors from the independent software reference.
use frame_sync::Timeline;
fn reset(t: &mut Timeline) {
    *t = Timeline::new(32);
    println!("0 0 0 0 0 0 0 {:032x}", t.state.word());
}
fn advance(t: &mut Timeline, p1: u8, p2: u8) {
    t.advance([p1, p2]);
    println!("1 {p1} {p2} 0 0 0 0 {:032x}", t.state.word());
}
fn correct(t: &mut Timeline, frame: u32, player: usize, input: u8) {
    let applied = t.correct(frame, player, input);
    println!(
        "2 0 0 {frame} {player} {input} {} {:032x}",
        u8::from(!applied),
        t.state.word()
    );
}
fn main() {
    let mut t = Timeline::new(32);
    reset(&mut t);
    correct(&mut t, 0, 0, 3); // no history
    for n in 0..32 {
        advance(&mut t, n % 4, (n + 1) % 4);
    }
    correct(&mut t, 0, 0, 2); // maximum retained depth
    correct(&mut t, 0, 1, 1); // rewrite same slot twice
    advance(&mut t, 0, 0);
    correct(&mut t, 0, 0, 3); // evicted
    correct(&mut t, 33, 0, 2); // current, not yet executed
    correct(&mut t, 34, 1, 2); // future
    reset(&mut t);
    correct(&mut t, 1, 0, 2); // reset clears occupied entries

    let mut seed = 0x426f_4409u32;
    for n in 0..3000 {
        seed ^= seed << 13;
        seed ^= seed >> 17;
        seed ^= seed << 5;
        advance(&mut t, (seed & 3) as u8, ((seed >> 2) & 3) as u8);
        if n % 3 == 0 {
            let depth = ((seed >> 8) % 35) + 1; // 1..35 includes evictions
            let f = t.state.frame.wrapping_sub(depth);
            correct(
                &mut t,
                f,
                (seed as usize >> 16) & 1,
                ((seed >> 20) & 3) as u8,
            );
        }
        if n % 41 == 0 {
            let depth = t.state.frame.min(32);
            let f = t.state.frame - depth;
            correct(&mut t, f, 0, ((seed >> 4) & 3) as u8);
            correct(&mut t, f, 1, ((seed >> 6) & 3) as u8);
        }
        if n % 257 == 256 {
            reset(&mut t);
        }
    }
}
