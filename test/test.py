"""Pin-level tests for project.v; no access to internal RTL hierarchy.

Drive inputs on falling edges, sample settled outputs in ReadOnly after
rising edges. Consecutive strobes deliberately exercise one command/clock.
"""
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, ReadOnly

Q = 3329
BEGIN, BYTE, SET_K, READ = 1, 2, 3, 4
BUSY, VALID, READY = 0x10, 0x20, 0x40
CLOCK_NS = 1000  # 1 MHz, matching info.yaml; not a timing-closure claim.


def zeta(k):
    reverse = int(f"{k:07b}"[::-1], 2)
    return pow(17, reverse, Q)


def expected(a, b, k):
    t = b * zeta(k) % Q
    return (a + t) % Q, (a - t) % Q


class Host:
    def __init__(self, dut):
        self.d = dut

    def status(self):
        return int(self.d.uio_out.value)

    def snapshot(self):
        return self.status(), int(self.d.uo_out.value), int(self.d.uio_oe.value)

    async def tick(self, cmd=0, data=0, *, ena=1, reset=False):
        await FallingEdge(self.d.clk)
        self.d.ena.value = ena
        self.d.rst_n.value = 0 if reset else 1
        self.d.ui_in.value = data
        self.d.uio_in.value = (0x08 | cmd) if cmd else 0
        await RisingEdge(self.d.clk)
        await ReadOnly()
        assert int(self.d.uio_oe.value) == 0xF0, "Wrong GPIO directions"
        assert self.status() & 0x8F == 0, "Reserved output bits are not zero"

    async def reset(self, ena=1):
        for _ in range(3):
            await self.tick(ena=ena, reset=True)
        await self.tick(ena=ena)
        assert self.status() == READY
        assert int(self.d.uo_out.value) == 0

    async def load(self, a, b, k=None):
        if k is not None:
            await self.tick(SET_K, k)
        await self.tick(BEGIN)
        packet = (a << 12) | b
        for shift in (16, 8, 0):
            await self.tick(BYTE, (packet >> shift) & 255)
        assert self.status() == BUSY

    async def wait_result(self):
        for _ in range(64):
            if self.status() & VALID:
                assert not self.status() & BUSY
                return
            await self.tick()
        raise AssertionError("Butterfly timed out after 64 clocks")

    async def read_result(self):
        packet = 0
        for _ in range(3):
            assert self.status() == VALID
            # Read current byte BEFORE consuming it with a READ command.
            packet = (packet << 8) | int(self.d.uo_out.value)
            await self.tick(READ)
        assert self.status() == READY
        assert int(self.d.uo_out.value) == 0
        return packet >> 12, packet & 0xFFF

    async def calculate(self, a, b, k):
        await self.load(a, b, k)
        await self.wait_result()
        result = await self.read_result()
        assert result == expected(a, b, k), (a, b, k, result, expected(a, b, k))
        return result


async def setup(dut):
    dut.clk.value = 0
    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0

