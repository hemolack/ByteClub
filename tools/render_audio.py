"""Render Robot Fighters' original mono effects. Run with Python, NumPy and SciPy.
The checked-in waves are ready for Godot. No Python dependency at runtime.
"""
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io.wavfile import write

RATE = 48000
OUT = Path(__file__).resolve().parents[1] / "audio"
OUT.mkdir(exist_ok=True)
rng = np.random.default_rng(499)
rand = rng.uniform
tau = 2 * np.pi


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def filter_band(x, lo, hi):
    return signal.sosfilt(signal.butter(2, (lo, hi), "bandpass", fs=RATE, output="sos"), x)


def noise(t, lo, hi):
    data = filter_band(rng.normal(size=len(t)), lo, hi)
    return data / max(data.std(), .0001)


def smooth_noise(t, hz):
    n = max(3, int(t[-1] * hz))
    return np.interp(t, np.linspace(0, t[-1], n), rng.normal(size=n))


def envelope(t, attack, decay):
    return (1 - np.exp(-t / attack)) * np.exp(-t / decay)


def mix(*events):
    """Arguments are (onset, samples, gain)."""
    length = max(round(s * RATE) + len(x) for s, x, _ in events)
    buf = np.zeros(length)
    for s, x, vol in events:
        start = round(s * RATE)
        buf[start:start+len(x)] += vol * x
    return buf


def burst(lo, hi, decay, attack=.00035):
    t = time(.009 + 5 * decay)
    return noise(t, lo, hi) * envelope(t, attack, decay)


def shell(freqs, decay, scale=1, scatter=.018):
    """Damped inharmonic modes excited by a single short impulse."""
    t = time(decay * 5)
    buf = np.zeros(len(t))
    for i, f in enumerate(freqs):
        f *= rand(1-scatter, 1+scatter) * scale
        tail = decay * rand(.60, 1.09) / (1 + f / 6600)
        buf += (rand(.66, 1.18) / (1+.12*i) * envelope(t, .00022, tail)
                * np.sin(tau*f*t + rand(-1, 1)))
    return buf / np.sqrt(len(freqs) / 2)


def thud(base, decay):
    t = time(5 * decay)
    return (np.sin(tau*base*(t+.015*(1-np.exp(-t/.009)))) +
            .58*noise(t, base*.73, base*2.3)) * envelope(t, .0012, decay)


def air(lo, hi, duration, attack=.01, flutter=23):
    t = time(duration)
    shape = (1-np.exp(-t/attack)) * (1-np.exp((t-duration)/(.16*duration)))
    return noise(t, lo, hi) * shape * np.clip(.85+.23*smooth_noise(t, flutter), .1, 1.4)


def room(length, first):
    # A few hard reflections followed by a dense, damped tail.
    t = time(length)
    ir = noise(t, 100, 5600) * np.exp(-6*t/length)
    ir[t < first] = 0
    ir /= np.linalg.norm(ir)
    for delay, gain in [(1, .44), (1.74, -.31), (2.28, .28), (3.61, .24)]:
        ir[round(first * delay * RATE)] += gain
    return ir


bench = room(.133, .0038)
arena = room(.61, .016)


def render(name, x, wet=.24, ui=False, loop=False):
    if wet:
        ir = bench if ui else arena
        tail = signal.fftconvolve(x, ir)
        x = np.pad(x, (0, len(tail)-len(x))) + wet*tail
    x = filter_band(x, 32, 17100)
    if loop:
        # Join steady regions with an equal-power overlap, away from startup.
        n = round(.22*RATE)
        x = x[n:]
        fade = np.linspace(0, np.pi/2, n)
        x[-n:] = x[-n:] * np.cos(fade) + x[:n] * np.sin(fade)
        x = x[n:]
    else:
        n = min(len(x)//2, 1100)
        x[-n:] *= np.linspace(1, 0, n)
        x[:12] *= np.linspace(0, 1, 12)
    # Match the loudest 50 ms across sounds while leaving room for transients.
    width = min(2400, len(x))
    energy = np.cumsum(x*x)
    level = np.sqrt((energy[width:]-energy[:-width]).max()/width)
    x = .91*np.tanh(x*(.225 if not loop else .17)/level)
    keep = np.flatnonzero(abs(x) > .00023)
    if not loop:
        x = x[:keep[-1]+340]
    write(OUT / (name + ".wav"), RATE, np.round(x * 32767).astype("<i2"))


def tap(f=1):
    return mix((0, shell([620, 1220, 1945, 3090, 4405], .007, f), .85),
               (0, burst(950, 8000, .004), 1), (.001, thud(285*f, .008), .57))


def latch(f=1):
    return mix((0, tap(f), 1), (.014, burst(840, 4300, .012), .34),
               (.023, tap(f*.62), .64), (.023, shell([228, 421, 718, 1371], .024, f), .40))


def ratchet(count, period, f):
    return mix(*[(period*i+rand(0, .0015), tap(f*rand(.86, 1.13)), rand(.4, 1))
                 for i in range(count)])


# Close-miked switches, catches and workshop fittings.
for i in range(3):
    render("click%d" % i, mix((0, tap(rand(1, 1.18)), 1),
                               (.011+i*.002, tap(.64), .32)), .12, True)
render("toggle", latch(1.18), .17, True)
render("fit", mix((0, ratchet(6, .016, 1.42), .48), (.08, latch(.81), 1),
                  (.102, shell([173, 298, 761, 904, 1280, 2640], .054), .56)), .22, True)
render("remove", mix((0, latch(.72), 1), (.035, air(340, 5300, .135), .15),
                     (.042, ratchet(4, .019, 1.65), .39)), .18, True)
render("spray", mix((0, tap(1.7), 1), (.007, air(2400, 12500, .22), .29),
                    (.012, air(660, 2820, .17), .14), (.193, tap(1.25), .35)), .11, True)
render("save", mix((0, latch(.89), .78), (.064, latch(1.29), 1)), .17, True)
render("buy", mix((0, latch(.77), 1), (.058, ratchet(5, .019, 1.8), .61),
                  (.106, shell([1240, 2350, 3587, 5919], .126), .36)), .23, True)

# Contact layers. Each impact has a hard attack, resonant body, then loose chatter.
profiles = {
    "wood": ([152, 262, 465, 668, 1100], .032, 2600, 76),
    "plastic": ([275, 574, 767, 1403, 1932], .045, 4800, 115),
    "alloy": ([383, 696, 1065, 1853, 2981, 4759], .137, 9300, 118),
    "steel": ([182, 321, 538, 841, 1142, 1754, 2802], .17, 8200, 87),
    "carbon": ([305, 496, 777, 1152, 1798], .054, 7200, 94),
}


def impact(kind, f=1):
    modes, tail, high, low = profiles[kind]
    return mix((0, burst(450, high, .011), .91), (.001, thud(low*f, .062), 1.05),
               (.001, shell(modes, tail, f), .83), (.003, burst(160, 1510, .042), .54),
               (.019, tap(f), .27), (.034, shell(modes, tail*.42, f*1.23), .22),
               (.057, burst(560, high, .012), .18))


def fragments(count, length, tone, ratio=1.0):
    events = []
    for _ in range(count):
        start = rand(0, length)
        f = ratio*rand(.58, 1.57)
        hit = shell([1201, 1678, 2429, 3647], .057, f) if tone else burst(620, 7200, .008)
        events.append((start, hit, rand(.24, .95)*(1-.74*start/length)))
    return mix(*events)


for name in profiles:
    for i in range(3):
        x = impact(name, [.91, 1.0, 1.13][i])
        if name in ("wood", "carbon"):
            x = mix((0, x, 1), (.005, fragments(10, .138, False), .54))
        render(name+str(i), x)

render("land", mix((0, thud(64, .093), 1.23), (0, impact("steel", .61), .72),
                   (.075, impact("plastic", .75), .43), (.101, fragments(7, .16, True), .17)))
render("bounce", mix((0, impact("steel", .65), 1), (.095, impact("steel", .82), .39),
                     (.158, impact("steel", .94), .20)), .31)
render("rip", mix((0, fragments(16, .19, False), .9), (.015, air(522, 5770, .19), .36),
                  (.078, impact("alloy", .69), .55), (.184, fragments(15, .53, True), .52)))
render("wheel", mix((0, burst(130, 5400, .026), .88), (.036, air(1210, 8120, .21), .30),
                    (.161, impact("plastic", .61), .49), (.356, thud(94, .061), .8),
                    (.488, thud(108, .046), .4)))
render("ko", mix((0, thud(58, .235), 1.15), (0, impact("steel", .62), 1.3),
                 (.009, burst(50, 642, .29), .68), (.05, burst(560, 5770, .16), .22),
                 (.072, fragments(30, .86, True, .68), .47),
                 (.27, impact("steel", .82), .48), (.451, impact("alloy", .77), .26)), .44)

# Variable speed shafts, noisy bearings, gear mesh and air chopped by blades.
def motor(duration, freq, gears, wobble=.014):
    t = time(duration)
    rate = np.broadcast_to(freq, t.shape) * (1+wobble*smooth_noise(t, 11))
    phase = tau * np.cumsum(rate) / RATE
    x = np.zeros_like(t)
    for k, weight in gears:
        x += np.sin(phase*k+rand(0, tau)) * weight * (1+.17*smooth_noise(t, 25))
    return x


def teeth(count, period, scale):
    events = []
    for i in range(count):
        f = scale * rand(.93, 1.09)
        when = i*period*(1+.27*i/count)
        tooth = mix((0, burst(710, 9200, .011), .95),
                    (0, shell([360, 688, 1270, 1894, 3619], .034, f), 1),
                    (0, thud(129*f, .023), 1.14))
        events.append((when, tooth, rand(.67, 1.07)*np.exp(-1.66*i/count)))
    return mix(*events)


def cutting(duration, speed, pitch):
    t = time(duration)
    load = 1-.32*np.sin(np.pi*t/duration)
    chatter = motor(duration, speed*load, [(1, 1), (2, .28)], .04)
    grit = (noise(t, 550, 7700)+noise(t, 260, 2000))*(.63+.43*chatter)
    grind = motor(duration, pitch*load, [(1,.42), (1.98,.28), (3.42,.19)], .055)
    env = np.sin(np.pi*t/duration)**.72
    return (grit+grind)*env


render("saw", mix((0, teeth(4, .019, 1.23), .66), (.007, cutting(.337, 178, 1050), .88),
                  (.06, fragments(8, .20, False), .23)))
render("disk", mix((0, teeth(3, .034, 1.4), .83), (.005, cutting(.21, 77, 753), .58),
                   (.01, fragments(9, .22, True), .18)))
render("drum", mix((0, teeth(7, .022, .73), 1), (.003, thud(74, .104), .73)))
render("bar", mix((0, teeth(2, .059, .91), 1), (.002, thud(61, .084), .8),
                  (.014, air(220, 4600, .181), .38), (.019, fragments(8, .23, True), .25)))
render("hammer", mix((0, thud(71, .092), 1.22), (.001, impact("steel", .61), 1.12),
                     (.08, latch(.72), .54), (.117, air(1640, 8100, .16), .18)))
render("axe", mix((0, teeth(2, .024, 1.42), .91), (.013, fragments(11, .083, False), .46),
                  (.073, shell([638, 852, 1103, 1760, 3854], .116), .38)))
render("flip", mix((0, latch(.67), 1), (.006, thud(97, .061), .82),
                   (.009, burst(670, 9800, .082), .74), (.015, air(1140, 6600, .346), .30),
                   (.195, impact("steel", .77), .45), (.352, latch(.62), .23)))


def actuator(duration, base):
    t = time(duration)
    freq = base*(1-np.exp(-t/.031))*(1-.41*t/duration)
    gear = motor(duration, freq, [(1, .45), (3,.32), (7,.25), (9.7,.15)], .031)
    return (gear+.37*noise(t, 390, 2250)) * np.sin(np.pi*t/duration)**.5


render("pump", mix((0, latch(.62), 1), (.012, actuator(.52, 191), .73),
                   (.011, air(500, 5150, .375), .24), (.424, impact("steel", .68), .42)))
render("lift", mix((0, latch(.8), .81), (.01, actuator(.63, 324), .51),
                   (.03, ratchet(17, .03, .81), .19), (.592, latch(.57), .78)))
render("clamp", mix((0, actuator(.29, 282), .66), (.01, ratchet(8, .021, .87), .63),
                    (.148, impact("steel", .80), 1), (.206, latch(.53), .54)))
render("crush", mix((0, actuator(.671, 142), .72), (.036, cutting(.448, 30, 397), .41),
                    (.102, teeth(5, .041, .69), .72), (.288, fragments(16, .38, False), .82),
                    (.543, impact("alloy", .72), .39)))
render("cast", mix((0, latch(.95), .77), (.009, burst(164, 3100, .037), 1.1),
                   (.011, thud(154, .046), .95), (.011, air(1460, 8800, .164), .38)))
render("snag", mix((0, air(560, 4600, .17), .42), (.02, fragments(15, .18, True, 1.26), .66),
                   (.057, thud(112, .046), .91), (.102, burst(880, 6300, .048), .45)))


def sparks(n, duration):
    return mix(*[(rand(0, duration), burst(1300, 12390, rand(.001, .009)), rand(.37, 1))
                 for _ in range(n)])


render("arc", mix((0, burst(1200, 11300, .034), .85), (0, thud(102, .104), .77),
                  (.016, sparks(29, .268), .78), (.02, actuator(.266, 96), .61)))
render("emp", mix((0, burst(320, 7750, .09), .65), (.004, thud(63, .2), 1),
                  (.028, sparks(37, .47), .74), (.004, actuator(.55, 121), .69)), .45)


def fire(duration):
    return mix((0, air(49, 332, duration, .029, 38), 1),
               (0, air(280, 1390, duration, .045, 52), .59),
               (.005, air(2000, 8500, duration, .065), .19))


render("torch", mix((0, burst(640, 5044, .048), .36), (.001, thud(84, .072), .87),
                    (.001, fire(.413), 1.05)), .19)
render("ignite", mix((0, fire(.68), .92), (.003, burst(90, 5300, .087), .77),
                     (.017, sparks(30, .58), .75), (.004, thud(64, .11), .84)))
duration = 2.86
t = time(duration)
render("burn", mix((0, noise(t, 86, 1014)*(.38+.13*smooth_noise(t, 14)), 1),
                   (0, sparks(195, duration), .53), (0, noise(t, 2400, 7810), .084)), 0, loop=True)
drive = motor(duration, 86, [(1,.47),(2,.31),(4,.28),(8,.24),(11,.21),(17,.11)], .023)
tread = noise(t, 60, 780)*(.34+.08*smooth_noise(t, 15))
render("drive", drive+tread+.15*noise(t, 645, 3800), 0, loop=True)
render("tracks", mix((0, tread+drive, .72), (0, ratchet(82, .034, .53), .54),
                     (0, teeth(72, .034, .57), .34)), 0, loop=True)
render("engine", motor(duration, 52, [(1,.82),(2,.5),(3,.4),(4,.21),(6,.22),(10,.18)],.038)
       +noise(t, 52, 608)*(.6+.35*np.sin(tau*52*t))+.19*noise(t, 430, 2950), 0, loop=True)
for name, freq, teeth_count in [("rotor", 29, 2), ("roll", 43, 5), ("blade", 58, 19)]:
    shaft = motor(duration, freq, [(2,.38),(4,.26),(8,.22),(15,.14),(teeth_count,.19)], .012)
    vane = motor(duration, freq, [(teeth_count,.45), (1,.22)])
    wind = noise(t, 95, 970 if name!="blade" else 3180)*(.42+.33*vane)
    # Two closely spaced bearing resonances and a rough meshing sideband.
    mesh = motor(duration, freq*23, [(1,.22), (1.029,.16), (2.02,.11)], .007)
    bearing = noise(t, freq*22, freq*24)*(.14+.10*vane)
    render(name, shaft+wind+mesh+bearing+.10*noise(t, 1050, 5210), 0, loop=True)

# A gate lock, a bout bell and a motor winding down replace menu melodies.
gong = shell([594, 903, 1211, 1747, 2333, 3719, 5618], .36, 1, .002)
render("start", mix((0, latch(.69), .9), (.08, air(180, 2250, .395), .31),
                    (.128, ratchet(10, .026, .65), .39), (.384, impact("steel", .69), .69),
                    (.641, gong, .63), (.641, tap(1.52), .8)), .34)
render("win", mix((0, impact("steel", .87), .48), (0, gong, .92),
                  (.265, gong, .69), (.265, tap(1.4), .88), (.48, fragments(11, .49, True), .18)), .40)
render("loss", mix((0, impact("steel", .55), .78), (.05, air(210, 5600, .65), .19),
                   (.03, actuator(.75, 103), .57), (.663, latch(.59), .47)), .33)
