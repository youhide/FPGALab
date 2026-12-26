//! Localhost-only experiment: two software peers exchange their real UDP inputs.
//! No public listener, NAT traversal, authentication, or retry protocol yet.
use frame_sync::{FrameInput, State};
use std::{io, net::UdpSocket, thread, time::Duration};

const SESSION: u64 = 0x4650_4741_4c41_4231;
const FRAMES: u32 = 600;

fn buttons(frame: u32, player: u8) -> u8 {
    ((frame / (11 + 3 * u32::from(player)) + u32::from(player)) % 4) as u8
}

fn play(socket: UdpSocket, player: u8) -> io::Result<State> {
    socket.set_read_timeout(Some(Duration::from_secs(2)))?;
    let mut state = State::default();
    let mut buf = [0; 64];
    for frame in 0..FRAMES {
        let local = FrameInput {
            session: SESSION,
            frame,
            player,
            buttons: buttons(frame, player),
        };
        socket.send(&local.encode())?;
        let n = socket.recv(&mut buf)?;
        let remote = FrameInput::decode(&buf[..n])
            .filter(|p| p.frame == frame && p.session == SESSION && p.player == 1 - player)
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidData, "unexpected input packet"))?;
        let mut input = [0; 2];
        input[player as usize] = local.buttons;
        input[remote.player as usize] = remote.buttons;
        state.tick(input);
    }
    Ok(state)
}

fn main() -> io::Result<()> {
    let a = UdpSocket::bind("127.0.0.1:0")?;
    let b = UdpSocket::bind("127.0.0.1:0")?;
    a.connect(b.local_addr()?)?;
    b.connect(a.local_addr()?)?;
    let left = thread::spawn(move || play(a, 0));
    let right = thread::spawn(move || play(b, 1));
    let left = left
        .join()
        .map_err(|_| io::Error::other("player 1 panicked"))??;
    let right = right
        .join()
        .map_err(|_| io::Error::other("player 2 panicked"))??;
    let mut expected = State::default();
    for frame in 0..FRAMES {
        expected.tick([buttons(frame, 0), buttons(frame, 1)]);
    }
    if left != right || left != expected {
        return Err(io::Error::other("desynchronized from reference"));
    }
    println!(
        "PASS: two UDP peers, {FRAMES} frames, {} input datagrams, equal to reference",
        FRAMES * 2
    );
    println!("checkpoint = {:032x}", left.word());
    Ok(())
}
