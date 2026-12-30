; the ball's zero page (included in main.s's .zeropage); 8.8 fixed point: the low byte first
bxl:    .res 1              ; x: the ball's left pair
bx:     .res 1
bdl:    .res 1              ; depth: the floor row under it
bd:     .res 1
bzl:    .res 1              ; height over the floor (lines; signed)
bz:     .res 1
vxl:    .res 1              ; the speeds (signed), per frame
vxh:    .res 1
vdl:    .res 1
vdh:    .res 1
vzl:    .res 1
vzh:    .res 1
bstate: .res 1              ; BHELD, BFLY (a shot on its way), BFREE
flight: .res 1              ; BFLY: frames until it reaches the rim
scored: .res 1              ; this ball already went in
drib:   .res 1              ; the dribble's frame
rnd:    .res 2              ; (Rnd in main.s)
spread: .res 1              ; Shoot: how far off the shot can go
ex:     .res 1              ; AtRim: the ball's distance to the rim's centre
ed:     .res 1
dv:     .res 1              ; SDiv
num:    .res 1
sgn:    .res 1
tt:     .res 1              ; Shoot: the frames of the flight
hoop:   .res 1              ; the hoop of the shot (0 right, 1 left) = the shooter's team
holder: .res 1              ; the player with the ball (BHELD)
goal:   .res 1              ; a basket: 1 + its hoop (src/players.s: Referee)
stealwait: .res 1           ; frames before the ball can be stolen again
nocatch: .res 1             ; a pass: its receiver, the only one who can catch it for nocatcht frames
nocatcht: .res 1
shotpts: .res 1             ; the shot's points: 2 or 3 (src/players.s ShotPts)
