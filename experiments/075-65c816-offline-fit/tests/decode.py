for address in range(1<<24):
    old_ram=address<0x4000
    new_ram=address>>14==0
    old_rom=0x8000<=address<=0x800c or address in (0xfffc,0xfffd)
    new_rom=(address>>4==0x800 and ((address>>2)&3!=3 or address&3==0)) or address>>1==0x7ffe
    assert (old_ram,old_rom)==(new_ram,new_rom),hex(address)
print("PASS all 16,777,216 address decode cases")
# Independently compare modular admission predicates for all positions in a
# retained four-frame window, including the 32-bit counter rollover and
# out-of-range representative offsets. The invariant is explicit.
MASK = (1<<32)-1
for floor in [0,1,100,0x7ffffffe,0x80000000,0xfffffffc,0xffffffff]:
    for age in range(5):
        current=(floor+age)&MASK
        for delta in [-0x80000000,-100,-2,-1,0,1,2,3,4,5,6,100,0x7fffffff]:
            confirm=(floor+delta)&MASK;unconfirmed=(current-confirm)&MASK
            old_floor=((confirm-floor)&MASK)<=((current-floor)&MASK)
            new_floor=age<=4 and (confirm-floor)&MASK<=age and unconfirmed<=4
            assert old_floor==new_floor
            for delta2 in [-1,0,1,2,3,4,5,0x7fffffff]:
                corr=(confirm+delta2)&MASK; ca=(corr-confirm)&MASK
                assert (old_floor and ca<unconfirmed)==(new_floor and ca<4 and ca<unconfirmed)
print("PASS bounded modular admission equivalence including rollover")
