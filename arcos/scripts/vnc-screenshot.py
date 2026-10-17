"""Saves one frame from a QEMU VNC server as PNG (standard library only).

QMP screendump can't read back a virgl (GL) scanout with -display egl-headless, but QEMU
still copies frames to its VNC server, so this works for both plain and GL graphics.

Usage: vnc-screenshot.py HOST:PORT FILE.png
"""

import socket
import struct
import sys
import zlib


def recv_exact(sock, n):
    buf = b""
    while len(buf) < n:
        chunk = sock.recv(n - len(buf))
        if not chunk:
            sys.exit("VNC server closed the connection")
        buf += chunk
    return buf


def write_png(path, width, height, rgb_rows):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    raw = b"".join(b"\x00" + row for row in rgb_rows)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(raw, 6)))
        f.write(chunk(b"IEND", b""))


def main():
    address, path = sys.argv[1:]
    host, port = address.rsplit(":", 1)
    with socket.create_connection((host, int(port)), timeout=10) as sock:
        recv_exact(sock, 12)  # server protocol version
        sock.sendall(b"RFB 003.008\n")
        count = recv_exact(sock, 1)[0]
        if 1 not in recv_exact(sock, count):
            sys.exit("VNC server requires authentication")
        sock.sendall(b"\x01")  # security type: none
        if struct.unpack(">I", recv_exact(sock, 4))[0] != 0:
            sys.exit("VNC security handshake failed")
        sock.sendall(b"\x01")  # shared session
        width, height = struct.unpack(">HH", recv_exact(sock, 4))
        recv_exact(sock, 16)  # server pixel format
        recv_exact(sock, struct.unpack(">I", recv_exact(sock, 4))[0])  # desktop name

        # 32 bpp little-endian, red/green/blue at bit shifts 16/8/0; raw encoding only.
        sock.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))
        sock.sendall(struct.pack(">BxHi", 2, 1, 0))
        sock.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, width, height))

        frame = bytearray(width * height * 4)
        msg_type = recv_exact(sock, 1)[0]
        if msg_type != 0:
            sys.exit(f"unexpected VNC message type {msg_type}")
        recv_exact(sock, 1)
        (rects,) = struct.unpack(">H", recv_exact(sock, 2))
        for _ in range(rects):
            x, y, w, h, encoding = struct.unpack(">HHHHi", recv_exact(sock, 12))
            if encoding != 0:
                continue  # pseudo-encodings such as desktop-size carry no pixels
            data = recv_exact(sock, w * h * 4)
            for row in range(h):
                start = ((y + row) * width + x) * 4
                frame[start:start + w * 4] = data[row * w * 4:(row + 1) * w * 4]

    rows = []
    for row in range(height):
        bgrx = frame[row * width * 4:(row + 1) * width * 4]
        rgb = bytearray(width * 3)
        rgb[0::3] = bgrx[2::4]
        rgb[1::3] = bgrx[1::4]
        rgb[2::3] = bgrx[0::4]
        rows.append(bytes(rgb))
    write_png(path, width, height, rows)


main()
