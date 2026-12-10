"""Pin-level tests for project.v; no access to internal RTL hierarchy.

Drive inputs on falling edges, sample settled outputs in ReadOnly after
rising edges. Consecutive strobes deliberately exercise one command/clock.
"""
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, ReadOnly, Timer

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
        # Gate-level cell models have propagation delay. ReadOnly alone only
        # settles this time step; it does not wait for future delayed events.
        # Sample 250 ns after the edge at our 1 MHz test clock, before falling.
        await Timer(CLOCK_NS // 4, unit="ns")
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
    dut.uio_in.value = 0
    cocotb.start_soon(Clock(dut.clk, CLOCK_NS, unit="ns").start())
    host = Host(dut)
    await host.reset()
    return host


@cocotb.test()
async def test_known_vector_and_all_twiddles(dut):
    h = await setup(dut)
    assert await h.calculate(1, 2, 0) == (3, 3328)
    for k in range(128):
        for a, b in ((0, 0), (1, 1), (0, 3328), (3328, 3328),
                     (3329, 3330), (4095, 4095), (0xABC, 0x123)):
            await h.calculate(a, b, k)


@cocotb.test()
async def test_random_arithmetic(dut):
    h = await setup(dut)
    rng = random.Random(20261210)
    for _ in range(1000):
        await h.calculate(rng.randrange(4096), rng.randrange(4096), rng.randrange(128))


@cocotb.test()
async def test_protocol_and_enable(dut):
    h = await setup(dut)
    # BYTE/READ/reserved commands must have no effect in idle.
    for cmd in (BYTE, READ, 5, 6, 7):
        await h.tick(cmd, 255)
        assert h.status() == READY
    # Begin a partial packet, pause with a strobed byte, then restart it.
    await h.tick(BEGIN)
    await h.tick(BYTE, 0xAA)
    snap = h.snapshot()
    for _ in range(4):
        await h.tick(BYTE, 0xFF, ena=0)
        assert h.snapshot() == snap
    await h.load(1234, 2345)  # BEGIN discards partial packet; default k=1.
    for _ in range(3):
        await h.tick()
    snap = h.snapshot()
    for _ in range(8):
        await h.tick(SET_K, 127, ena=0)
        assert h.snapshot() == snap
    # Busy commands must not corrupt the active operation or change k.
    for cmd in (SET_K, BEGIN, BYTE, READ, 7):
        await h.tick(cmd, 127)
    await h.wait_result()
    snap = h.snapshot()
    for _ in range(8):
        await h.tick()  # Output backpressure.
        assert h.snapshot() == snap
    for _ in range(4):
        await h.tick(READ, ena=0)
        assert h.snapshot() == snap
    # Invalid commands while output is pending must not discard it.
    for cmd in (SET_K, BEGIN, BYTE, 7):
        await h.tick(cmd, 127)
        assert h.snapshot() == snap
    assert await h.read_result() == expected(1234, 2345, 1)
    await h.load(111, 222)  # Verify index still retained as 1.
    await h.wait_result()
    assert await h.read_result() == expected(111, 222, 1)
    # Upper index bit is ignored: 0x81 selects index 1.
    await h.tick(SET_K, 0x81)
    await h.load(555, 777)
    await h.wait_result()
    assert await h.read_result() == expected(555, 777, 1)


@cocotb.test()
async def test_reset_recovery(dut):
    h = await setup(dut)
    for phase in ("partial", "busy", "output"):
        await h.tick(SET_K, 127)
        if phase == "partial":
            await h.tick(BEGIN)
            await h.tick(BYTE, 0xFF)
        else:
            await h.load(4095, 3328)
            if phase == "output":
                await h.wait_result()
            else:
                for _ in range(5):
                    await h.tick()
        await h.reset(ena=0)  # Reset must work even while disabled.
        await h.load(321, 123)  # Default k must be restored to 1.
        await h.wait_result()
        assert await h.read_result() == expected(321, 123, 1)


@cocotb.test()
async def test_cpu_driven_forward_ntt(dut):
    """896 hardware transactions vs independent direct odd-root evaluation.

    The CPU retains polynomial memory and the len/j/k loops. This does not
    imply those loops or a full-polynomial RAM exist inside the chip.
    """
    h = await setup(dut)
    rng = random.Random(3329)
    original = [rng.randrange(Q) for _ in range(256)]
    values = original.copy()
    k = 1
    for length in (128, 64, 32, 16, 8, 4, 2):
        for start in range(0, 256, 2 * length):
            await h.tick(SET_K, k)
            for j in range(start, start + length):
                await h.load(values[j], values[j + length])
                await h.wait_result()
                values[j], values[j + length] = await h.read_result()
            k += 1
    # Direct evaluation of even/odd coefficient polynomials, not another
    # implementation of the same butterfly schedule.
    reference = []
    for i in range(128):
        reverse = int(f"{i:07b}"[::-1], 2)
        root = pow(17, 2 * reverse + 1, Q)
        for parity in (0, 1):
            reference.append(sum(original[2*j + parity] * pow(root, j, Q)
                                 for j in range(128)) % Q)
    assert values == reference, "CPU-driven forward NTT differs from direct evaluation"