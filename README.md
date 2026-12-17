# luthier

![the opening](screenshots/opening.png)

Make an instrument: a marimba bar by bar, a zither from its top up, a set
of drums lug by lug, a flute hole by hole. You never set a note or a timbre
— you take wood off, glue a brace, tighten a lug, drill a hole, tap or blow
and listen, until it sounds right, as an instrument maker does. What it
sounds like comes from what you made.

## Install

- **norns-js**: open the scripts store (the bag button, top right), find it on the *made for
  norns-js* shelf, press **get**, then **restart** when the page asks.
- **norns**: in maiden, `;install https://github.com/pinktentacle/luthier`,
  then SYSTEM > RESTART once so its engine is loaded.

## Play

Choose what the workshop makes in PARAMETERS (*the workshop makes*: bars, a
zither, drums, a flute). Each has three places, K1 + E1 to go from one to the next:
**the rack**, **the bench**, **the frame**. Each starts with the workshop's
own instrument in the frame, so there is something to play at once, and
keeps its own rack, bench and frame.

Everywhere in the frame: **E2** chooses, **K3** plays, **K2** takes it to
the bench (or to the rack for an empty place), **hold K1** puts a hand on
it all and stops it ringing.

### Bars: a marimba, a balafon, a glockenspiel...

**The frame** starts with eight bars of rosewood in C. **E3** where the
mallet lands — the middle is round, the end bright; **E1** the mallet:
yarn, rubber, plastic, brass.

On the screen, the first line gives the bar you have chosen: its note (G4), its wood (rosewood), how far its note is from the one its place asks for, in cents (+0), and three marks, one for the note and one for each of its two overtones, each an *o* when it is in tune. The bars hang on two rails with a tube under each. At the bottom are the mallet (rubber) and where it lands on the bar (the middle).

![the frame: a rosewood marimba, the G being struck](screenshots/frame.png)

**The rack** holds planks of nine materials in three lengths, no two alike
(some have a knot). E2 / E3 the material / the length, K3 tap it, K2 take
it. The apprentice cuts it to about the right length for you (*the
apprentice cuts to length*, if you would rather saw it yourself).

On the rack screen, the wood is named at the top between arrows. The three planks are its three lengths, the chosen one the lightest. Under them are its size, a knot if it has one, the note it gives as it is, and a few words on the wood.

![the rack: three lengths of a balafon's kosso wood, the longest chosen](screenshots/rack.png)

**The bench**: under the bar, the tuner — its note against the one its
place asks for, its two first overtones against the style's ratios (1:4:10
a marimba, 1:3:6 a xylophone).

On the bench screen, the top line names the tool and its setting (here the gouge, 1.5 mm, medium width). The bar is seen from the side. Under it, the tuner has a line for the note (1) and for each overtone (2 and 3): its name, or its ratio to the note, and a slider with a white mark that sits on the line when it is in tune, and *ok* at the right when it is close enough.

![the bench: a bar of D tuned 1:4:10, a gouge about to pass](screenshots/bench.png)

| | |
|---|---|
| E1 | the tool: saw, plane, gouge, drill, resonator |
| E2 | where (E3 for the saw, finer) |
| E3 | how much: the plane's and the gouge's depth |
| K1 + E3 | the gouge's width, narrow to a whole arch |
| K2 | cut |
| K3 | tap it, and see it vibrate |
| K1 + K2 | hang it in the frame |
| K1 + K3 | throw it away |

Hollowing the middle lowers a bar, sawing its ends raises it, and the
overtones are tuned by where the arch is deepest. Nothing comes back once
cut: take too much and it is too low (saw it shorter), too much in one place
and it splits. Drill its two holes where it does not move (tap it and
watch) and it rings longest. A tube under it, its stopper moved with E3,
makes it louder when tuned to it; a gourd adds a balafon's buzz.

Here the tool is the *resonator*, a tube 313 mm long. The mark on the slider is on the line, *ok*: the air in the tube and the bar are both at 262 Hz. The curve at the bottom is what the tube makes louder, and the ticks under it are the bar's note and its overtones; the first tick stands under the highest peak.

![the bench: a tube of 313 mm tuned to the bar above it](screenshots/resonator.png)

### A zither

**The frame** is the box with its strings, longest at the top. **E3** turns
the selected string's peg (K1 + E3, finely) — you hear it as you turn, and
too far, it snaps; **E1** the finger, the plectrum or a hammer; **K1 + E2**
where it is plucked, near the bridge (bright) to the middle (round). **K2**
strings an empty place, or restrings one, with the kind chosen on the rack;
**K1 + K2** takes the top off, to the bench.

On the screen, the first line is the string you have chosen: its note (E4), its kind (nylon) and *ok* when it is in tune. The strings run across the box, longest at the top; the one being plucked is drawn white, and the dark disc is the soundhole. At the bottom are what plucks (the hammer) and where: near the bridge, in the middle, or so many per cent in.

![a zither: the E string ringing](screenshots/zither.png)

**The rack** has two shelves (E3): tops of spruce, cedar, maple, paulownia
and koa; strings of gut, nylon, silk, steel and wound bronze. E2 chooses,
K3 taps a top or plucks a string, K2 takes a top to the bench or makes that
string kind the one to string with.

On the shelf of tops, the name is at the top between arrows. The board is drawn with its grain, then its thickness, its density and a few words on how it sounds.

![the zither's rack, the tops: spruce](screenshots/zither-rack.png)

On the shelf of strings, the coil is the kind you are looking at. *in use* says it is the one K2 strings with in the frame. Under it are the tension it is made for, what it breaks at, and its sound.

![the zither's rack, the strings: nylon, in use](screenshots/zither-strings.png)

**The bench** is the top, free, seen from above — darker where it is
thinner.

| | |
|---|---|
| E1 | the tool: plane, scraper, brace, soundhole, sand |
| plane | E3 the depth, K2 plane it all |
| scraper | E2 / E3 where, K2 scrape there |
| brace | E2 where, E3 across or along the grain, K2 glue it |
| soundhole | E2 where, E3 its size, K2 cut it (it only grows) |
| sand | K2 the speaker under it on or off, E2 its frequency (K1 + E2 finely) |
| K3 | tap the top |
| K1 + K2 | glue it on the box |
| K1 + K3 | throw it away |

With the speaker on, sweep slowly: near each of the top's modes the sand
leaps off where it moves and gathers where it does not, and the figure
draws itself. On the right, the second and fifth modes: violin makers tune
the fifth (the "ring") an octave over the second. The soundhole sets the
air's resonance, the deepest the box can speak; braces across the grain
stiffen the top where wood is weakest.

In the picture, the sand has gathered along the lines where the top does not move. The top line is the tool (sand) and the frequency of the speaker, with *on*. On the right, *m2* and *m5* are the frequencies of the second and fifth modes, *x1.91* the ratio between them and *-83 c* how far that is from an octave; *air* is the frequency of the air in the box, and under it its note.

![its top on the bench: sand on a Chladni figure](screenshots/chladni.png)

### Drums

**The frame** starts with a tabla tarang, a tabla for each note. **E3** where
the drum is struck, the centre (a thud) to the rim (ringing); **E1** a hand
(with the slap of the skin), a soft mallet or a stick.

On the screen, the first line gives the drum you have chosen: its note (E4), its shell (tabla) and *ok* when it is in tune. Each ring is a drum, the chosen one lit. At the bottom are what strikes (the hand) and where: the centre, the rim, or so many per cent out.

![a tabla tarang: a tabla for each note](screenshots/drums.png)

**The rack**: shells (E3 to the other shelf for heads) — a frame drum open
behind, a deep tom, a clay goblet with a bass in its air, a copper kettle,
a tabla, three sizes each — and heads of goatskin, calfskin, mylar and
two-ply. K2 takes a shell to the bench with the head chosen, slack.

On the shelf of shells, the shell is seen from the side, its head the white line on top, with its size and what its air does to the sound.

![the drums' rack, the shells: a clay goblet](screenshots/drum-rack.png)

On the shelf of heads, *in use* says which skin the next drum gets. Under it are its weight and the tension it takes before it splits.

![the drums' rack, the heads: goatskin, in use](screenshots/drum-heads.png)

**The bench**: the drum from above, its six lugs, each lug's tension drawn
outside the rim.

| | |
|---|---|
| E1 | the tool: lugs, all lugs, paste, gel, head |
| lugs | E2 which lug, E3 turn it (K1 + E3, finely), K3 tap near it |
| all lugs | E3 turns all six together |
| paste | K2 a layer of paste at the centre, K1 + K2 scrape one off |
| gel | E2 / E3 where, K2 lay a pad of gel, K1 + K2 take it off |
| head | K2 a new head (the rack's), slack |
| K1 + K2 | put it in the set |
| K1 + K3 | throw it away |

Tap near each lug and turn until the beating stops: uneven lugs split the
modes into two close pitches that beat (the tuner says how far, and draws
the nodal line). Paste at the centre, layer by layer, pulls the head's
modes into a harmonic series, as on a tabla — too much and they go past.
Too tight, and the head splits.

In the picture the tool is *lugs*: the drum is seen from above with its six lugs, and the line across the head is the nodal line of the mode that split. On the right are the lug and its tension, the head's pitch, how far it is from the note wanted (+9 c to B4), how uneven the split is (13 c), whether the modes are in harmony, and how tight the head is, out of what it can take.

![a drum on the bench: one lug too tight, the (1,1) mode split](screenshots/drum-bench.png)

### A flute

A fipple flute, a whistle or a recorder: each place in the frame is a
fingering — every hole closed for the first, one more opened from the bottom
for each next. It plays one note at a time, as long as you blow.

On the frame screen, the first line gives the fingering you have chosen: its note (F4), the material of the tube (bamboo) and *ok* when it is in tune. The tube is drawn from the side with its holes. Each square is a fingering, with its note under it, the white one being blown. At the bottom are how it is blown (tongued) and how hard (normal).

![a bamboo flute, the F being blown](screenshots/flute.png)

**The frame**: **K3** blows the fingering chosen with **E2** (turn E2 while
blowing to slur to the next note); **E3** how hard — soft is a little flat,
strong a little sharp and brighter, overblown jumps to the octave; **E1**
tongued (a crisp start, and each new note re-tongued), breathed, or with
vibrato.

**The rack**: tubes of bamboo, cane, boxwood, brass and clay (E2), each in
three bores, narrow to wide (E3). K3 blows one as it is, K2 takes it to the
bench — the apprentice cuts it to length for the lowest note.

On the rack screen, the three tubes are the three bores of one material, with the knots of the bamboo. The small line at the left marks the one chosen, and under them are its bore, its length and the note it gives as it is.

![the flute's rack: bamboo in three bores, the middle one chosen](screenshots/flute-rack.png)

**The bench**: the tube from the side, the window at the left; under it,
the whole scale at a glance — each fingering's note (a square, on the line
when in tune) and its octave (a dash).

In the picture, the tool is *wax* and the box marks the fingering chosen. At the bottom are that fingering's note and its octave, each *ok* when it is in tune.

![the flute on the bench: every note and its octave at a glance](screenshots/flute-bench.png)

| | |
|---|---|
| E1 | the tool: saw, drill, file, wax |
| E2 | where along the tube |
| E3 | the drill's size; for the others, which fingering |
| K1 + E3 | which fingering, with any tool |
| K2 | saw the end off, drill (on a hole: widen it), file a hole wider, press a dab of wax into it |
| E3 left (wax) | scrape the wax off |
| K3 | blow the fingering, as long as you hold it |
| K1 + K2 | the flute is ready: to the frame |
| K1 + K3 | throw it away |

A hole further up, or wider, raises its note; wax lowers it again; sawing
the end raises only the notes the end decides. The octaves are never quite
true — thick walls and wide bores pull them flat — and getting the scale
and its octaves both right is the flute maker's whole art. Holes drilled
too close crack the wall between them.

**Grid** (optional; 64, 128 or 256): one column a place, as tall as the grid
(on a 64 with more than eight places, the first eight are above the others,
each column four keys tall); the bottom row plays the middle of
a bar, the middle of a string, the centre of a drum, higher rows nearer the
end, the bridge, the rim. Each column lights as it rings. For the flute, a
key blows its fingering as long as it is held, higher rows harder (the top
ones overblown); the last key held sounds.

**MIDI**: notes coming in play the place whose note they are (for the flute:
its fingering, or the one an octave below, overblown; held as long as the
note); every note played can go out (*notes out to*).

## Parameters

- **luthier** — what the workshop makes; bars tuned like a marimba, a
  xylophone or free; how many places (4 to 15; for the flute, its
  fingerings, with a hole fewer); the scale and the lowest note; A4; the
  apprentice
- **playing** — how hard, the gourds' membranes, the room, volume
- **midi**
- **the workshop** — keep everything as a named file, bring one back, the
  workshop's own instrument, a new empty frame

What is on the benches and in the frames is kept between sessions.

## How it works

Each **bar** is a free beam whose thickness varies along it; its modes are
worked out every time it is cut (finite elements, then the eigenvalues of
the result). A uniform bar gives the textbook 1 : 2.76 : 5.40; an arch
brings the second up to 4 and the third toward 10, as on a real marimba.
The workshop's marimba was made by a search over the same model.

Each **top** is an orthotropic plate — wood is ten times stiffer along its
grain than across — with its own thickness everywhere, its braces and its
hole; its modes come from a Rayleigh-Ritz solution over products of beam
functions, the same eigenvalue problem, checked against Leissa's free
square plate to one percent. Glued on the box, they and the air in it
colour each **string**, whose partials are stretched by its stiffness
(a thick steel string is a little bell) and excited by where and with what
it is plucked; the box radiates the ones it is near, and drains them.

Each **drum** head is a circular membrane, its modes at the zeros of the
Bessel functions; the shell's air moves them (a kettle's to 1 : 1.5 : 2 :
2.5, as timpani), the lugs split them, and the paste harmonises them as
C. V. Raman described for the tabla.

Each **flute** is worked out as flute designers do: the air column as a
transmission line, from its radiating end up to the window, every length of
tube losing a little at its walls (more if rough), every hole shunting it
— open, a short radiating chimney; closed, a pocket of air under the
finger. Its notes are where the column, seen from the window, offers the
least impedance; a plain tube gives the harmonic series to a few cents. The
flute's sound is built on that: the note, its harmonics as strong as the
column supports them, breath noise coloured by its resonances, the chiff of
each attack. The workshop's flute was made by the same model, its length
and then each hole found in turn.

The sound is those modes, each ringing as long as the material, the cords,
the box or the air lets it, struck by a mallet, a finger or a hand whose
contact time decides how many of them speak.

## Licence

MIT, see [LICENSE](LICENSE).
