#!/usr/bin/env python3
"""Record one recitation from a headset mic as a 16 kHz mono 16-bit WAV (what the model wants).

  python record.py --list                 # show the microphones PipeWire sees
  python record.py recordings/2-4.wav     # auto-pick the headset mic, press Enter to stop
  python record.py out.wav --device NAME  # force a source (a name from --list)

Headsets:
  * wired EarPods (3.5 mm) on the laptop's combo jack: the jack's "Microphone" port is selected for you.
  * Bluetooth earbuds/AirPods: connect them first (bluetoothctl connect <MAC>). Their mic only works in the
    "headset" (HFP) profile, so the script switches to it while recording and switches back afterwards.
"""
import argparse, json, os, subprocess, sys, threading, time, wave

import numpy as np

MAX_S = 30  # the model takes one ayah / phrase of at most 30 s


def pactl_json(*args):
    return json.loads(subprocess.run(['pactl', '-f', 'json', *args], capture_output=True, text=True, check=True).stdout)


def sources():
    return [s for s in pactl_json('list', 'sources') if not s['name'].endswith('.monitor')]


def describe(s):
    port = s.get('active_port') or '-'
    ports = ', '.join(f"{p['name']}({p.get('availability', '?')})" for p in s.get('ports', []))
    return f"{s['name']}\n    {s.get('description', '')}  active port: {port}  ports: {ports or '-'}"


def bluetooth_to_headset():
    """Switch a connected Bluetooth card to its headset (mic) profile. Returns (card, previous profile) or None."""
    for c in pactl_json('list', 'cards'):
        if not c['name'].startswith('bluez_card.'):
            continue
        profiles = c.get('profiles', {})
        usable = [p for p, v in profiles.items() if p.startswith('headset-head-unit') and v.get('available', True)]
        if not usable:
            continue
        # mSBC = 16 kHz wideband speech, exactly the model's rate; CVSD is 8 kHz (works, but muffled)
        best = sorted(usable, key=lambda p: ('msbc' not in p, 'cvsd' in p))[0]
        prev = c.get('active_profile')
        if prev != best:
            subprocess.run(['pactl', 'set-card-profile', c['name'], best], check=True)
            time.sleep(1.5)  # let the bluez source appear
        print(f"bluetooth: {c.get('properties', {}).get('device.description', c['name'])} → profile {best}")
        return c['name'], prev
    return None


def pick_source():
    """bluetooth headset > wired headset mic on the combo jack > (warn) internal mic. Returns (name, undo)."""
    undo = None
    bt = bluetooth_to_headset()
    if bt:
        card, prev = bt
        undo = (lambda: subprocess.run(['pactl', 'set-card-profile', card, prev])) if prev else None
        for s in sources():
            if s['name'].startswith('bluez_input.'):
                return s['name'], undo
        print('warning: switched the Bluetooth card to headset mode but no bluez input appeared', file=sys.stderr)
    for s in sources():
        for p in s.get('ports', []):
            # the combo jack's headset mic (analog-input-mic / analog-input-headset-mic), when something is plugged in
            if p['name'] in ('analog-input-mic', 'analog-input-headset-mic') and p.get('availability') != 'not available':
                if s.get('active_port') != p['name']:
                    subprocess.run(['pactl', 'set-source-port', s['name'], p['name']], check=True)
                    old = s.get('active_port')
                    undo = (lambda n=s['name'], o=old: subprocess.run(['pactl', 'set-source-port', n, o])) if old else None
                print(f"wired headset mic: {s.get('description', s['name'])} → port {p['name']}")
                return s['name'], undo
    print('\n*** No headset mic found: plug the EarPods in or connect the Bluetooth earbuds. ***\n'
          '*** Falling back to the default (internal) microphone.                          ***\n', file=sys.stderr)
    return '@DEFAULT_SOURCE@', None


def record(source, out):
    cmd = ['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y', '-f', 'pulse', '-i', source,
           '-t', str(MAX_S), '-ac', '1', '-ar', '16000', '-sample_fmt', 's16', out]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    print(f'● recording from {source}  (Enter to stop, max {MAX_S} s)')
    t0 = time.time()
    stop = threading.Thread(target=lambda: (sys.stdin.readline(), proc.poll() is None and proc.communicate(b'q')),
                            daemon=True)
    stop.start()
    while proc.poll() is None:
        print(f'\r  {time.time() - t0:5.1f} s', end='', flush=True)
        time.sleep(0.1)
    print()
    if proc.returncode not in (0, 255):
        sys.exit(f'ffmpeg failed ({proc.returncode})')


def report(out):
    with wave.open(out) as f:
        x = np.frombuffer(f.readframes(f.getnframes()), '<i2').astype(np.float32) / 32768
        rate = f.getframerate()
    if not len(x):
        sys.exit('empty recording')
    peak, rms = float(np.abs(x).max()), float(np.sqrt((x ** 2).mean()))
    db = 20 * np.log10(max(rms, 1e-9))
    print(f'saved {out}: {len(x) / rate:.1f} s, peak {peak:.2f}, level {db:.0f} dBFS')
    if peak < 0.05:
        print('  ⚠ very quiet: is this the right mic? (try --list / --device)')
    elif peak > 0.99:
        print('  ⚠ clipping: move the mic a little away or lower the input volume')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('out', nargs='?', help='output .wav')
    ap.add_argument('--list', action='store_true', help='list microphones and exit')
    ap.add_argument('--device', help='source name from --list (skips auto-detection)')
    ap.add_argument('--play', action='store_true', help='play the recording back afterwards')
    a = ap.parse_args()
    if a.list:
        for s in sources():
            print(describe(s))
        return
    if not a.out:
        ap.error('give an output file, e.g. recordings/2-4.wav')
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    source, undo = (a.device, None) if a.device else pick_source()
    try:
        input('press Enter to start… ')
        record(source, a.out)
    finally:
        if undo:
            undo()
    report(a.out)
    if a.play:
        subprocess.run(['pw-play', a.out])


if __name__ == '__main__':
    main()
