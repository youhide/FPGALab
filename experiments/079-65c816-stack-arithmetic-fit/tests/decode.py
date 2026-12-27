# Independently check every possible 24-bit address against inclusive ROM
# intervals. The trap byte at 0x01900c is a real immutable ROM location.
for address in range(1 << 24):
    expected_ram = address < 0x4000
    expected_rom = (0x8000 <= address <= 0x8008 or
                    0x8100 <= address <= 0x8108 or
                    0x19000 <= address <= 0x19012 or
                    address in (0xfffc, 0xfffd))
    expected_write = 0x180 <= address <= 0x1ff or address in (0x2000, 0x2001)
    actual_ram = address >> 14 == 0
    actual_rom = ((address >> 4 == 0x800 and address & 0xf <= 8) or
                  (address >> 4 == 0x810 and address & 0xf <= 8) or
                  (address >> 5 == 0xc80 and address & 0x1f <= 18) or
                  address >> 1 == 0x7ffe)
    actual_write = address >> 7 == 3 or address >> 1 == 0x1000
    assert (expected_ram, expected_rom, expected_write) == (actual_ram, actual_rom, actual_write), hex(address)
print("PASS all 16,777,216 address decode/write gate cases")
