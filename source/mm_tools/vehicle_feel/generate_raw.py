#!/usr/bin/env python3
"""Generate the raw vehicle sounds with ElevenLabs text-to-sound-effects.

    ELEVENLABS_API_KEY=... python generate_raw.py <out dir> [name ...]

One mp3 per entry of SOUNDS. Existing files are kept, so a stopped run can be continued and a single sound can be
redone by deleting its file. master_sounds.py turns the mp3s into the game's .ogg files (assets/). The key is read from
the environment only; never write it into the repo.
"""
import json, os, sys, time, urllib.error, urllib.request

REC = ", clean close-up field recording, no music, no voices, no other traffic"
# key: (engine character, starter, horn, tyres)
CARS = {
    "truck": ("a big lifted 4x4 pickup truck with a gasoline V8 and loud dual exhaust",
              "a lifted V8 pickup truck starter cranking then the engine catching with a deep bark",
              "a deep American pickup truck horn, one confident honk",
              "big chunky off-road mud tires of a pickup truck sliding sideways on asphalt, low rubbery howl and scrub"),
    "sedan": ("a tired 1990s four cylinder family sedan with a slightly loose exhaust",
              "an old 1990s sedan starter motor cranking twice and the small engine starting",
              "a cheap 1990s sedan car horn, one medium beep",
              "narrow car tires of a sedan screeching through a hard corner on dry asphalt"),
    "van": ("an old heavy cargo van with a rattly V8 engine and loose metal shelves",
            "an old cargo van starter grinding then the engine rumbling to life with body rattle",
            "an old work van horn, one flat tired honk",
            "a heavy top-loaded cargo van sliding, tires groaning and moaning on asphalt with suspension creaks"),
    "coupe": ("a 2000s import tuner coupe with a high strung turbo four cylinder and fart can exhaust",
              "a tuned turbo four cylinder sports coupe starting with a crisp high rev flare",
              "a compact sports car horn, one bright double beep",
              "low profile sport tires of a tuner car drifting, high pitched sustained squeal"),
    "rig": ("a heavy duty dually diesel truck with a turbocharged inline six clattering and turbo whistle",
            "a big diesel truck engine cranking slowly then clattering to life with turbo whine",
            "a powerful dual trumpet truck air horn, one long blast",
            "locked dual rear wheels of a heavy diesel truck juddering and skidding on pavement, deep growling screech"),
    "bus": ("a yellow school bus with a big old diesel engine and whining transmission",
            "an old school bus diesel engine starting, slow crank and heavy clatter",
            "a school bus horn, one loud two-tone honk",
            "a long school bus skidding with locked air brakes, big tires hopping and howling"),
    "gt": ("an American muscle car with a supercharged V8, aggressive cam lope and open headers",
           "a muscle car V8 starting with a violent roar and cammed lopey settle",
           "a classic muscle car dual-note horn, one honk",
           "wide rear tires of a muscle car doing a burnout, thick smoky sustained squeal"),
    "golf": ("a gas powered golf cart with a tiny single cylinder engine",
             "a golf cart pedal click and its tiny engine starting",
             "a tiny golf cart squeeze bulb clown horn, one honk",
             "small soft golf cart tires chirping and scrubbing on pavement"),
    "tuk": ("a Bangkok tuk-tuk three wheeler with a two stroke engine",
            "a kick started two stroke tuk-tuk engine sputtering then catching",
            "a cheerful tuk-tuk scooter horn, quick double chirp",
            "three small scooter tires chirping and skittering sideways on asphalt"),
}
KARTS = {
    "kart1": "a racing go-kart with a 100cc two stroke engine",
    "kart2": "a futuristic electric racing kart with a smooth turbine-like motor whine",
    "kart3": "an off-road dune buggy kart with a thumpy single cylinder dirt bike engine",
    "kart4": "a small yard kart with a four stroke lawnmower style engine tuned to rev high",
    "kart5": "a twin engine kart with two buzzing two stroke motors slightly out of tune with each other",
    "kart6": "a heavy fat-tire kart with a grumbling big bore V-twin engine",
}
S = {}
for k, (eng, start, horn, skid) in CARS.items():
    S[k + "_idle"] = (eng + " idling in place, steady constant idle" + REC, 4, True)
    S[k + "_lo"] = (eng + " driving at a steady low rpm under load, perfectly constant rpm, engine and exhaust only" + REC, 4, True)
    S[k + "_hi"] = (eng + " held at a steady very high rpm at full throttle, perfectly constant rpm, engine and exhaust only" + REC, 4, True)
    S[k + "_start"] = (start + REC, 2.2, False)
    S[k + "_horn"] = (horn + REC, 1.4, False)
    S[k + "_skid"] = (skid + ", continuous steady sound" + REC, 3, True)
for k, eng in KARTS.items():
    S[k + "_lo"] = (eng + " driving at a steady low rpm, perfectly constant rpm, motor only" + REC, 4, True)
    S[k + "_hi"] = (eng + " held at a steady very high rpm at full throttle, perfectly constant rpm, motor only" + REC, 4, True)
S.update({
    "kart_idle": ("a racing go-kart two stroke engine idling, steady popping putter" + REC, 4, True),
    "kart_start": ("a go-kart pull start, one quick rip and the small engine buzzing to life" + REC, 1.8, False),
    "kart_horn": ("a silly loud toy kart horn, quick beep beep", 1.0, False),
    "kart_skid": ("small slick racing kart tires squealing in a long drift on smooth asphalt, continuous" + REC, 3, True),
    "tank_idle": ("a battle tank diesel engine idling, huge low rumble with metallic tick, steady" + REC, 4, True),
    "tank_lo": ("a huge monster machine with a deep slow diesel engine at a steady low rpm under load, perfectly constant rpm, engine and exhaust only" + REC, 4, True),
    "tank_hi": ("a huge monster machine with a roaring big diesel engine at steady full throttle, perfectly constant rpm, engine and exhaust only" + REC, 4, True),
    "tank_start": ("a battle tank engine starting, turbine whine into a huge diesel roar" + REC, 3, False),
    "tank_skid": ("gigantic heavy rubber tractor tires sliding sideways on concrete, deep slow howling groan, continuous" + REC, 3, True),
    "tank_boom": ("a battle tank ammunition explosion, enormous close blast with metal turret ripping off, long rolling tail", 5, False),
    "dozer_skid": ("bulldozer steel tracks slipping and grinding on pavement, continuous screech and rumble" + REC, 3, True),
    "boom_car1": ("a car gas tank exploding very close, sharp crack, huge fireball whoosh, deep bass thump, debris raining", 4, False),
    "boom_car2": ("a burning car blowing up on a city street, violent blast with shattering glass and tearing metal", 4, False),
    "boom_car3": ("a movie car bomb, massive punchy explosion, sub bass hit, flames roaring and metal parts clattering down", 4.5, False),
    "boom_heavy1": ("a fuel truck explosion, gigantic double blast with rolling fireball and long distant echo through the city", 5.5, False),
    "boom_heavy2": ("a school bus exploding, enormous deep blast, windows shattering all at once, huge metal body crashing down", 5.5, False),
    "boom_kart1": ("a small go-kart engine blowing up, sharp punchy bang, parts pinging and bouncing, one spring boing", 2.5, False),
    "boom_kart2": ("a small fuel tank popping with a tight loud explosion and little metal parts scattering on the road", 2.5, False),
    "boom_far": ("a huge explosion heard from many blocks away in a city, deep delayed boom with echo rolling between buildings", 5, False),
    "boom_second": ("a secondary fuel explosion, sudden fireball whoosh and deep thump", 2.5, False),
    "debris": ("car parts raining down on asphalt after an explosion, metal panels, bolts and glass landing and settling", 3, False),
    "ignite": ("gasoline catching fire with a deep sudden whoomph", 1.6, False),
    "fire_small": ("small engine fire crackling and hissing under a car hood, steady" + REC, 4, True),
    "fire_big": ("a car fully engulfed in flames, big roaring crackling fire, steady" + REC, 4, True),
    "steam": ("a broken radiator hissing steam under pressure, steady" + REC, 3, True),
    "backfire1": ("a damaged car engine backfiring, one loud exhaust bang", 0.9, False),
    "backfire2": ("a damaged engine coughing and popping twice through the exhaust", 1.1, False),
    "crash1": ("a car crashing hard into a concrete wall, crunching metal and breaking headlight glass", 1.8, False),
    "crash2": ("a violent front end car crash, heavy crumpling metal impact, bumper breaking off", 1.8, False),
    "crash_heavy": ("a heavy truck slamming into a wall, massive deep metal impact with shaking cargo", 2.2, False),
    "bump1": ("a car bumper knocking a wall at low speed, dull plastic and metal thud", 0.8, False),
    "bump2": ("a light fender bender, short crunchy bump", 0.8, False),
    "kart_crash": ("a go-kart slamming into a tire barrier, hollow tube frame clank and rubber bounce", 1.0, False),
    "scrape": ("car body panels scraping along a concrete wall with sparks, continuous metal grinding" + REC, 3, True),
    "land1": ("a car landing hard after a jump, suspension bottoming out, tires slapping, chassis thud", 1.2, False),
    "land2": ("a heavy truck landing from a big jump, huge suspension crunch and bouncing", 1.6, False),
    "land_kart": ("a go-kart landing from a jump, springy rubber slap and frame rattle", 0.8, False),
    "splash": ("car tires hitting a puddle of thick milk, big wet splash", 1.2, False),
    "slide_wet": ("tires hydroplaning and slipping helplessly on a thick slippery liquid, wet slither, continuous" + REC, 3, True),
    "whoosh": ("a car flying through the air past the camera, wind rushing whoosh", 1.6, False),
    "nitro": ("a nitrous oxide boost kicking in on a small racing engine, sharp hiss and surge", 1.4, False),
    "rkt_fire": ("a small rocket launched from a vehicle mounted launcher, punchy thoomp and fast screaming whoosh away", 1.6, False),
    "rkt_load": ("a rocket sliding into a metal launch tube and locking, two mechanical clicks and a clunk", 0.9, False),
    "rkt_lock": ("a missile lock on warning tone, two quick rising electronic beeps", 0.6, False),
    "rkt_up": ("a mechanical weapon rack unfolding from a kart, servo whir and metal latch", 1.2, False),
    "roof_thud": ("a person jumping onto a car roof, hollow sheet metal thump and flex", 0.8, False),
})
SOUNDS = S


def main():
    out = sys.argv[1]; names = sys.argv[2:] or sorted(S); key = os.environ["ELEVENLABS_API_KEY"]
    os.makedirs(out, exist_ok=True)
    for n in names:
        p = os.path.join(out, n + ".mp3")
        if os.path.exists(p): continue
        text, dur, loop = S[n]
        body = json.dumps({"text": text, "duration_seconds": dur, "prompt_influence": 0.45, "loop": loop,
                           "model_id": "eleven_text_to_sound_v2"}).encode()
        for attempt in range(4):
            try:
                r = urllib.request.Request("https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128", body,
                                           {"xi-api-key": key, "Content-Type": "application/json"})
                d = urllib.request.urlopen(r, timeout=120).read()
                open(p, "wb").write(d); print(n, len(d), flush=True); break
            except urllib.error.HTTPError as e:
                msg = e.read()[:300].decode("utf-8", "replace"); print(n, "HTTP", e.code, msg, flush=True)
                if e.code in (401, 402, 403) or "quota" in msg: sys.exit(1)
                time.sleep(4 + 6 * attempt)
            except Exception as e:
                print(n, "retry", e, flush=True); time.sleep(4)


if __name__ == "__main__":
    main()
