#!/usr/bin/env python3
"""Independent local Snes9x libretro verification of our original three-background Mode 1 full frame ROM.
Third-party emulator/ROM materials are not downloaded or distributed by this script.
"""
import ctypes as C
from pathlib import Path
import argparse,struct,sys,zlib
ENV=C.CFUNCTYPE(C.c_bool,C.c_uint,C.c_void_p)
VIDEO=C.CFUNCTYPE(None,C.c_void_p,C.c_uint,C.c_uint,C.c_size_t)
AUDIO=C.CFUNCTYPE(None,C.c_int16,C.c_int16)
BATCH=C.CFUNCTYPE(C.c_size_t,C.c_void_p,C.c_size_t)
POLL=C.CFUNCTYPE(None)
INPUT=C.CFUNCTYPE(C.c_int16,C.c_uint,C.c_uint,C.c_uint,C.c_uint)
class Game(C.Structure):
    _fields_=[('path',C.c_char_p),('data',C.c_void_p),('size',C.c_size_t),('meta',C.c_char_p)]
class Info(C.Structure):
    _fields_=[('library_name',C.c_char_p),('library_version',C.c_char_p),('valid_extensions',C.c_char_p),('need_fullpath',C.c_bool),('block_extract',C.c_bool)]
def full_png(samples,w,h,path):
    raw=bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            v=samples[y*w+x];raw.extend(((v>>n)&31)*255//31 for n in (0,5,10))
    def chunk(k,p):return struct.pack(">I",len(p))+k+p+struct.pack(">I",zlib.crc32(k+p)&0xffffffff)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+
                     chunk(b"IDAT",zlib.compress(raw,9))+chunk(b"IEND",b""))
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('core',type=Path);p.add_argument('rom',type=Path);p.add_argument('out',type=Path);args=p.parse_args()
    args.out.mkdir(parents=True,exist_ok=True);lib=C.CDLL(str(args.core.resolve()))
    rom=args.rom.read_bytes();memory=C.create_string_buffer(rom);path=str(args.rom.resolve()).encode();game=Game(path,C.cast(memory,C.c_void_p),len(rom),None)
    directory_bytes=str(args.out.resolve()).encode()
    pixel_format=0;latest=None;buttons=0
    @ENV
    def env(cmd,data):
        nonlocal pixel_format
        if cmd==10:
            pixel_format=C.cast(data,C.POINTER(C.c_int))[0];return pixel_format in(0,1,2)
        if cmd in (3,17):
            C.cast(data,C.POINTER(C.c_bool))[0]=cmd==3;return True
        if cmd in (9,31):
            C.cast(data,C.POINTER(C.c_char_p))[0]=directory_bytes;return True
        if cmd==39:
            C.cast(data,C.POINTER(C.c_uint))[0]=0;return True
        # SET_INPUT_DESCRIPTORS, SET_CONTROLLER_INFO, SET_SUPPORT_NO_GAME.
        return cmd in (11,35,18)
    @VIDEO
    def video(data,w,h,pitch):
        nonlocal latest
        if data:latest=(w,h,pitch,C.string_at(data,pitch*h),pixel_format)
    @AUDIO
    def audio(l,r):pass
    @BATCH
    def batch(data,frames):return frames
    @POLL
    def poll():pass
    @INPUT
    def input_state(port,device,index,id):
        if port!=0 or device!=1:return 0
        return buttons if id==256 else int(bool(buttons&(1<<id)))
    lib.retro_set_environment.argtypes=[ENV];lib.retro_set_video_refresh.argtypes=[VIDEO]
    lib.retro_set_audio_sample.argtypes=[AUDIO];lib.retro_set_audio_sample_batch.argtypes=[BATCH]
    lib.retro_set_input_poll.argtypes=[POLL];lib.retro_set_input_state.argtypes=[INPUT]
    lib.retro_load_game.argtypes=[C.POINTER(Game)];lib.retro_load_game.restype=C.c_bool
    lib.retro_get_memory_data.argtypes=[C.c_uint];lib.retro_get_memory_data.restype=C.c_void_p
    lib.retro_get_memory_size.argtypes=[C.c_uint];lib.retro_get_memory_size.restype=C.c_size_t
    lib.retro_set_controller_port_device.argtypes=[C.c_uint,C.c_uint]
    lib.retro_get_system_info.argtypes=[C.POINTER(Info)]
    lib.retro_set_environment(env);lib.retro_set_video_refresh(video);lib.retro_set_audio_sample(audio)
    lib.retro_set_audio_sample_batch(batch);lib.retro_set_input_poll(poll);lib.retro_set_input_state(input_state)
    lib.retro_init()
    info=Info();lib.retro_get_system_info(C.byref(info));print(info.library_name.decode(),info.library_version.decode())
    lib.retro_set_controller_port_device(0,1)
    if not lib.retro_load_game(C.byref(game)):raise RuntimeError('Snes9x refused original ROM')
    if lib.retro_get_memory_size(2)!=131072:raise RuntimeError('unexpected system RAM')
    ptr=lib.retro_get_memory_data(2)
    def state():return tuple(C.string_at(ptr+0x20,5))
    def full_samples():
        w,h,pitch,data,fmt=latest
        if w<128 or h<128:raise RuntimeError('reference raster too small')
        samples=[]
        for y in range(h):
            for x in range(w):
                if fmt==2:
                    v=struct.unpack_from('<H',data,y*pitch+2*x)[0];r=v>>11;g=(v>>6)&31;b=v&31
                elif fmt==0:
                    v=struct.unpack_from('<H',data,y*pitch+2*x)[0];r=(v>>10)&31;g=(v>>5)&31;b=v&31
                elif fmt==1:
                    v=struct.unpack_from('<I',data,y*pitch+4*x)[0];r=(v>>19)&31;g=(v>>11)&31;b=(v>>3)&31
                else:raise RuntimeError('pixel format')
                samples.append(r|(g<<5)|(b<<10))
        return w,h,samples
    try:
        for _ in range(24):lib.retro_run()
        if C.string_at(ptr+0x60,1)!=b"\xa5":raise RuntimeError("original sprite program did not finish")
        observed=C.string_at(ptr+0x40,10)
        print("readback", observed.hex())
        if observed!=bytes.fromhex("14140030100200001414"):raise RuntimeError("OAM readback discrepancy")
        (args.out/"reference-read.hex").write_text("".join(f"{v:02x}\n" for v in observed))
        w,h,all_pixels=full_samples()
        assert (w,h)==(256,224),(w,h)
        crop=all_pixels
        (args.out/"reference.hex").write_text("".join(f"{v:04x}\n" for v in crop))
        full_png(crop,256,224,args.out/"reference.png")
        full_png(all_pixels,w,h,args.out/"reference-full.png")
        print("reference raster",w,h,"format",pixel_format)
    finally:
        lib.retro_unload_game();lib.retro_deinit()
if __name__=='__main__':main()
