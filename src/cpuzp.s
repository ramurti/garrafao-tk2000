; the computer's players (src/cpu.s)
level:  .res 1              ; 1 easy, 2, 3 hard
ck:     .res 1              ; the keys being made
ctx:    .res 1              ; where it goes: the figure's left pair, the feet's row
ctd:    .res 1
crel:   .res 1              ; its jump shot: the frame it lets SPACE go
cspotx: .res 1              ; its attack: the spot it shoots from
cspotd: .res 1
ctimer: .res 1              ; frames left before it shoots from wherever it is
