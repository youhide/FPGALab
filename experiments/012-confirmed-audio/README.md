# Experiment 012 · Confirmed Audio

**Question:** Can an output peripheral emit each confirmed event once without playing speculative events that later disappear during rollback?

![Waveform captured from the RTL output](waveform.svg)

A real audio system must distinguish reversible simulation state from irreversible output. Pixels can be replaced by a later image, but previously played audio cannot be unplayed. This experiment uses a bounded frame-indexed event journal and a confirmation gate, then drives a small deterministic audio test-signal peripheral.

This is an event-delivery study, **not** an emulation of a console audio processing unit or a music sequencer.

## Reproduce

```sh
cd experiments/012-confirmed-audio
bash test.sh
```

To save the actual signed samples and accepted event trace:

```sh
CAPTURE_PATH=./samples.txt EVENTS_PATH=./events.txt bash test.sh
```

The [short WAV test signal](test-pulses.wav) contains the 896 signed output samples from the simulation, packed as mono 16-bit PCM at an illustrative 8 kHz. The waveform above plots those exact samples. The file is an instrument test signal, not a soundtrack; the sample rate is chosen for the evidence export, not measured in hardware.

[Read the study and measurements →](RESULTS.md)

## Contract

- The gate retains an eight-frame speculative window, indexed by frame with a validity bit and exact tag. The test allows two event kinds per frame.
- Submitting or correcting an event mask **replaces** the previous speculative mask; no event is emitted just because the simulation predicted it.
- Only the next consecutively confirmed frame can emit events. An explicitly empty frame can be confirmed, but missing data cannot. After confirmation, the frame is no longer writable and duplicated confirmation is rejected.
- Ready/valid flow control preserves each event's frame and kind until the sink accepts it. The sink independently holds every sample until consumed; it cannot drop or repeat an accepted event because it is still busy.
- Modular frame arithmetic supports wrap within the bounded history. Reset clears unconfirmed events and starts a new output session; it must be coordinated with the output sink.

The current model deliberately adds confirmation latency in exchange for an exact once-only event policy within a session. Actual game audio requires a considered policy for immediate local sound, remote events, playback scheduling, mixing and the audio processing unit's internal phase/state. External transport must supply the confirmed frame, and this test does not independently establish network confirmation integrity. No physical audio device, I²S timing, analog output or latency was measured.
