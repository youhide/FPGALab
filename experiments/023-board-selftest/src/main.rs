// Generate the autonomous test ROM from the independent Rust rally timeline.
use frame_sync::Timeline;

const DEPTH: usize = 256;
fn emit(
    rows: &mut Vec<String>,
    expected: u128,
    op: u8,
    p1: u8,
    p2: u8,
    frame: u32,
    player: u8,
    input: u8,
    reject: bool,
    end: bool,
) {
    let cmd = u64::from(op)
        | (u64::from(p1) << 2)
        | (u64::from(p2) << 4)
        | (u64::from(frame) << 6)
        | (u64::from(player) << 38)
        | (u64::from(input) << 39)
        | (u64::from(reject) << 41)
        | (u64::from(end) << 42);
    rows.push(format!("{cmd:011x}{expected:032x}"));
}
fn main() {
    let mut timeline = Timeline::new(32);
    let mut rows = Vec::new();
    let mut seed = 0x2371d29fu32;
    let mut corrections = 0;
    let mut rejected = 0;
    let mut max_depth = 0;
    emit(
        &mut rows,
        timeline.state.word(),
        0,
        0,
        0,
        0,
        0,
        0,
        true,
        false,
    );
    rejected += 1;
    for i in 0..160u32 {
        seed ^= seed << 13;
        seed ^= seed >> 17;
        seed ^= seed << 5;
        // Alternate periodic paddle limits and randomized inputs.
        let a = if i % 19 < 5 { 1 } else { (seed & 3) as u8 };
        let b = if i < 85 {
            1
        } else if i % 23 < 7 {
            2
        } else {
            ((seed >> 2) & 3) as u8
        };
        timeline.advance([a, b]);
        emit(
            &mut rows,
            timeline.state.word(),
            1,
            a,
            b,
            0,
            0,
            0,
            false,
            false,
        );
        if i % 7 == 6 {
            let depth = 1 + ((seed >> 5) & 31).min(timeline.state.frame - 1);
            let f = timeline.state.frame - depth;
            let player = ((seed >> 13) & 1) as u8;
            let buttons = ((seed >> 14) & 3) as u8;
            assert!(timeline.correct(f, player as usize, buttons));
            emit(
                &mut rows,
                timeline.state.word(),
                2,
                0,
                0,
                f,
                player,
                buttons,
                false,
                false,
            );
            corrections += 1;
            max_depth = max_depth.max(depth);
        }
        if i == 63 || i == 127 {
            let f = timeline.state.frame - 32;
            assert!(timeline.correct(f, 1, 3));
            emit(
                &mut rows,
                timeline.state.word(),
                2,
                0,
                0,
                f,
                1,
                3,
                false,
                false,
            );
            corrections += 1;
            max_depth = 32;
        }
        if i % 25 == 24 {
            // A future/nonexistent frame must be rejected without mutation.
            let f = timeline.state.frame;
            assert!(!timeline.correct(f, 0, 1));
            emit(
                &mut rows,
                timeline.state.word(),
                2,
                0,
                0,
                f,
                0,
                1,
                true,
                false,
            );
            rejected += 1;
            if i > 32 {
                let old = timeline.state.frame - 33;
                assert!(!timeline.correct(old, 1, 2));
                emit(
                    &mut rows,
                    timeline.state.word(),
                    2,
                    0,
                    0,
                    old,
                    1,
                    2,
                    true,
                    false,
                );
                rejected += 1;
            }
        }
    }
    let checked = rows.len();
    while rows.len() < DEPTH {
        emit(
            &mut rows,
            timeline.state.word(),
            0,
            0,
            0,
            0,
            0,
            0,
            false,
            true,
        );
    }
    assert_eq!(rows.len(), DEPTH);
    println!("{}", rows.join("\n"));
    eprintln!("ROM: {checked} commands; 160 advances; {corrections} restores; {rejected} rejections; maximum replay depth {max_depth}; final {:032x}",timeline.state.word());
}
