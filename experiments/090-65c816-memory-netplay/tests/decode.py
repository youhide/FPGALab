# Independent interval model for the immutable program, vectors and
# two-page write admission contract, across the complete address space.
for address in range(1 << 24):
    expected_rom = (0x8000 <= address <= 0x8017 or
                    0x8100 <= address <= 0x810c or
                    0x8200 <= address <= 0x820c or
                    address in (0xffea, 0xffeb, 0xffee, 0xffef, 0xfffc, 0xfffd))
    actual_rom = ((address >> 4 == 0x800 or (address >> 4 == 0x801 and address & 15 <= 7)) or
                  (address >> 4 == 0x810 and address & 15 <= 12) or
                  (address >> 4 == 0x820 and address & 15 <= 12) or
                  address >> 1 in (0x7ff5, 0x7ff7, 0x7ffe))
    expected_write = 0x180 <= address <= 0x1ff or address in (0x2000, 0x2001, 0x2004, 0x2005, 0x2008, 0x2009, 0x200c, 0x200d, 0x2010, 0x2011)
    actual_write = address >> 7 == 3 or (address >> 4 == 0x200 and address & 2 == 0) or address >> 1 == 0x1008
    assert (expected_rom, expected_write)==(actual_rom, actual_write), hex(address)
print("PASS all 16,777,216 interrupt program/vector and write gate addresses")
