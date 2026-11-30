#!/usr/bin/env python3
import sys

PROTO_TABLE = {6: "tcp.port", 17: "udp.port"}

def main():
    for line in sys.stdin:
        try:
            print(convert_to_wireshark(line), end="")
        except:
            print(line, end="")
            print("invalid input in stdin", file=sys.stderr)

def convert_to_wireshark(flow_id):
    src, dst, proto = flow_id.split("-")
    proto = int(proto)
    src_ip, src_port = src.rsplit(":", maxsplit=1)
    dst_ip, dst_port = dst.rsplit(":", maxsplit=1)
    if proto == 1:
        return f"ip.addr == {src_ip} && ip.addr == {dst_ip} && icmp"
    return f"ip.addr == {src_ip} && {PROTO_TABLE[proto]} == {src_port} && ip.addr == {dst_ip} && {PROTO_TABLE[proto]} == {dst_port}"

if __name__ == "__main__":
    main()
