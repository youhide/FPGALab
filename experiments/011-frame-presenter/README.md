# Experiment 011 · Frame Presenter

**Question:** Can the display continue scanning a coherent image while rollback and rendering proceed independently, and adopt a corrected image only at a raster boundary?

![Double-buffer frame presentation architecture](architecture.svg)

The rollback core from [experiment 003](../003-rollback-engine) provides a stable published game state. This study adds an original indexed Rally renderer and a double-buffered raster presenter. The renderer captures the state at the beginning of a render, while the existing rollback controller is free to correct subsequent inputs.

## Actual raster captures

These PNGs come from the pixels emitted by the SystemVerilog presenter in simulation. Both images represent logical game frame 34, before and after late corrections. The native 160×120 raster is enlarged 4× with nearest-neighbor scaling.

<table><tr><td align="center"><b>Before correction</b><br/><img src="before.png" width="320" alt="Original presented frame 34"/></td><td align="center"><b>Corrected frame</b><br/><img src="after.png" width="320" alt="Corrected presented frame 34"/></td></tr></table>

[Measured results →](RESULTS.md)

## Reproduce

```sh
cd experiments/011-frame-presenter
bash test.sh
```

To preserve both native-resolution raster captures:

```sh
BEFORE_PATH=./before.ppm CAPTURE_PATH=./after.ppm bash test.sh
```

The tracked PNGs are conversions of those captured PPM pixels, enlarged only for inspection.

## Architecture

- Producer and display use independent simulated clocks. The producer submits a frame tag and exactly 19,200 palette indices for a 160×120 image. The display scans its front bank continuously with fixed synthetic blanking intervals.
- The source may abort an incomplete image; an abort before the final accepted pixel leaves the front bank untouched. A submitted complete image cannot be withdrawn from the pending handoff, so only a presentation-ready state should be submitted.
- Once the source completes the back bank, it toggles a request; the display synchronizes that toggle and changes banks only at the next raster boundary. The completed frame's tag is held stable until acknowledgment returns through its synchronized toggle. The display retains the old image in the meantime.
- The source can reuse the old front bank only after the acknowledgment returns. The two independently clocked memory ports never intentionally access the same banking allocation while ownership belongs to the other domain.

### Hardware boundary

The clocks and RAM are modeled in RTL. The toggle synchronizers and stable-bundled metadata are a design intent, not physical CDC sign-off. A real target must constrain the crossings, prove stable data timing, infer or instantiate suitable dual-port RAM, coordinate reset between clock domains, and use a standard video timing/scaler/HDMI adapter. This study tests no metastability, hardware timing closure or video device. No physical capture is claimed.
