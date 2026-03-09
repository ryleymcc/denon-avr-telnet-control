#!/usr/bin/env python3
import argparse
import socket
import time
import sys

DEFAULT_PORT = 23  # Denon IP control = TCP port 23 (telnet)

INPUT_ALIASES = {
    # friendly -> Denon protocol suffix
    "cbl": "SAT/CBL",
    "sat": "SAT/CBL",
    "sat/cbl": "SAT/CBL",
    "game": "GAME",
    "pc": "GAME",       # common use
    "tv": "TV",
    "tv audio": "TV",
    "media": "MPLAY",
    "mplay": "MPLAY",
    "bluetooth": "BT",
    "bt": "BT",
    "aux1": "AUX1",
    "aux2": "AUX2",
}


def send_command(host, command, port=DEFAULT_PORT, timeout=3.0):
    """
    Open a socket connection to the AVR, send a single command, and return any response.
    """
    full_cmd = command + "\r"  # Denon commands end with CR (0x0D)

    try:
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
            sock.settimeout(timeout)
            print(f"Connecting to {host}:{port} ...")
            sock.connect((host, port))
            sock.send(full_cmd.encode("ascii"))
            print(f"Sent: {repr(full_cmd)}")

            time.sleep(0.2)

            sock.settimeout(0.5)
            try:
                resp = sock.recv(1024).decode("ascii", errors="ignore")
                if resp:
                    print("Raw response from AVR:")
                    print(resp)
                else:
                    print("No response received (this can still be OK for simple commands).")
            except socket.timeout:
                resp = ""
                print("No response received (this can still be OK for simple commands).")

            return resp

    except Exception as e:
        print(f"Error talking to AVR: {e}")
        sys.exit(1)


def get_power_state(host, port=DEFAULT_PORT):
    """
    Query the AVR for its power state using PW?.
    Returns "ON", "STANDBY", or None if unknown.
    """
    resp = send_command(host, "PW?", port=port)
    if not resp:
        return None

    resp = resp.strip()
    if "PWON" in resp:
        return "ON"
    if "PWSTANDBY" in resp:
        return "STANDBY"
    return None


def map_windows_volume_to_denon_mv(win_vol, min_mv=0, max_mv=98):
    """
    Map Windows master volume (0-100) to a Denon MVxx value (0-99).
    """
    win_vol = max(0, min(100, int(win_vol)))
    span = max_mv - min_mv
    mv = round(min_mv + span * (win_vol / 100.0))
    mv = max(0, min(99, mv))
    return mv


def parse_subwoofer_level_from_response(resp):
    """
    Parse PSSWL responses. Handles both 2-digit (38-62) and 3-digit (e.g. 455)
    where 500 ~= 0.0 dB, 495 = -0.5 dB, etc.
    Returns a float dB value or None if not found.
    """
    if not resp:
        return None

    # Flatten to tokens
    tokens = []
    for line in resp.replace("\r", "\n").splitlines():
        line = line.strip()
        if not line:
            continue
        tokens.append(line)
        tokens.extend(line.split())

    for tok in tokens:
        if tok.startswith("PSSWL"):
            parts = tok.split()
            if len(parts) >= 2:
                tok = parts[1]
            else:
                continue
        if not tok.isdigit():
            continue
        val = int(tok)
        if val >= 200:
            level_db = (val - 500) / 10.0  # 500 => 0.0 dB, 495 => -0.5 dB
        else:
            level_db = val - 50  # 50 => 0 dB
        return level_db
    return None


def main():
    parser = argparse.ArgumentParser(
        description="Denon AVR IP control (power, input, volume, mute) over TCP."
    )
    parser.add_argument(
        "host",
        help="IP address or hostname of the AVR (e.g. 192.168.2.12)",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=DEFAULT_PORT,
        help=f"TCP port for IP control (default: {DEFAULT_PORT})",
    )

    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--on", action="store_true", help="Turn AVR power ON (PWON)")
    group.add_argument("--off", action="store_true", help="Put AVR in STANDBY (PWSTANDBY)")
    group.add_argument("--status", action="store_true", help="Query AVR power status (PW?)")
    group.add_argument(
        "--toggle-power",
        action="store_true",
        help="Toggle AVR power based on current state (PW? -> PWON/PWSTANDBY)",
    )
    group.add_argument(
        "--input",
        metavar="NAME",
        help=(
            "Set input source, e.g. 'SAT/CBL', 'GAME', 'TV', 'MPLAY', 'BT'. "
            "Common aliases: cbl, game, tv, media, bt."
        ),
    )
    group.add_argument(
        "--volume",
        type=int,
        metavar="PERCENT",
        help="Set AVR volume based on Windows master volume (0-100).",
    )
    group.add_argument(
        "--mute",
        choices=["on", "off"],
        help="Set AVR mute state (on/off).",
    )
    group.add_argument(
        "--subwoofer-level",
        type=int,
        metavar="DB",
        help="Set subwoofer channel level in dB (-12 to +12). 0 keeps calibration.",
    )
    group.add_argument(
        "--subwoofer-up",
        action="store_true",
        help="Raise subwoofer level by 1 dB (PSSWL UP).",
    )
    group.add_argument(
        "--subwoofer-down",
        action="store_true",
        help="Lower subwoofer level by 1 dB (PSSWL DOWN).",
    )
    group.add_argument(
        "--subwoofer-get",
        action="store_true",
        help="Query current subwoofer level (PSSWL ?).",
    )

    args = parser.parse_args()
    host = args.host
    port = args.port

    if args.on:
        cmd = "PWON"
        print("Power: ON")
    elif args.off:
        cmd = "PWSTANDBY"
        print("Power: STANDBY")
    elif args.status:
        cmd = "PW?"
    elif args.toggle_power:
        state = get_power_state(host, port=port)
        if state == "ON":
            cmd = "PWSTANDBY"
            print("AVR is ON -> switching to STANDBY")
        elif state == "STANDBY":
            cmd = "PWON"
            print("AVR is STANDBY -> switching ON")
        else:
            print("Could not determine AVR power state (no action taken).")
            return
    elif args.input:
        key = args.input.strip()
        proto_suffix = INPUT_ALIASES.get(key.lower(), key.upper())
        cmd = "SI" + proto_suffix
        print(f"Setting input source to: {proto_suffix}")
    elif args.volume is not None:
        win_vol = args.volume
        mv = map_windows_volume_to_denon_mv(win_vol)
        cmd = f"MV{mv:02d}"
        print(f"Setting volume: Windows {win_vol}% -> Denon {cmd}")
    elif args.mute:
        if args.mute == "on":
            cmd = "MUON"
        else:
            cmd = "MUOFF"
        print(f"Setting mute: {args.mute.upper()}")
    elif args.subwoofer_level is not None:
        level_db = args.subwoofer_level
        if not -12 <= level_db <= 12:
            parser.error("Subwoofer level must be between -12 and +12 dB.")
        param = 50 + level_db  # Denon spec: 50 = 0dB, +/-12 range (38-62)
        cmd = f"PSSWL {param:02d}"
        print(f"Setting subwoofer level: {level_db:+d} dB -> {cmd}")
    elif args.subwoofer_up:
        cmd = "PSSWL UP"
        print("Adjusting subwoofer: +1 dB -> PSSWL UP")
    elif args.subwoofer_down:
        cmd = "PSSWL DOWN"
        print("Adjusting subwoofer: -1 dB -> PSSWL DOWN")
    elif args.subwoofer_get:
        resp = send_command(host, "PSSWL ?", port=port)
        level_db = parse_subwoofer_level_from_response(resp)
        if level_db is None:
            print("Could not parse subwoofer level from response.")
            return
        print(f"Subwoofer level: {level_db:+.1f} dB")
        print(f"SUBWOOFER_LEVEL_DB={level_db:+.1f}")
        return
    else:
        parser.error(
            "You must choose one of: --on / --off / --status / --toggle-power "
            "/ --input / --volume / --mute / --subwoofer-level / --subwoofer-up / --subwoofer-down / --subwoofer-get"
        )
        return

    send_command(host, cmd, port=port)


if __name__ == "__main__":
    main()
