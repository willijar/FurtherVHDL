-- SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : bist: built-in self-test for the adder
-- Project   : FurtherVHDL practical
-- Author    : your name
--------------------------------------------------------------------------------
-- Purpose:
-- Test the adder (adder_cut) by itself: on a start pulse, apply every
-- non-zero 8-bit test pattern once from an LFSR, compress the adder's
-- responses into a 16-bit signature (a MISR), and compare the signature with
-- the fault-free (golden) one. See the Built-In Self-Test chapter of the
-- workbook and the Built-In Self-Test video. Test it with: task bist_testbench
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bist is
  generic (
    -- the fault-free signature: find it by simulating the fault-free adder
    golden : std_logic_vector(15 downto 0) := x"0000");
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;                     -- synchronous reset
    start     : in  std_logic;                     -- begin a self-test
    tpg       : out std_logic_vector(7 downto 0);  -- test pattern: adder inputs a & b
    response  : in  std_logic_vector(4 downto 0);  -- adder outputs cout & s
    signature : out std_logic_vector(15 downto 0); -- the compressed responses
    done      : out std_logic;                     -- '1' when the test has finished
    pass      : out std_logic);                    -- '1' if the signature matched (when done)
end entity bist;

architecture rtl of bist is
  -- TODO: your design. You will need:
  --  - an 8-bit maximal-length LFSR to generate the test patterns;
  --  - a 16-bit MISR to compress the responses into a signature;
  --  - a controller that counts the patterns and sets done and pass.
begin
  tpg       <= (others => '0');
  signature <= (others => '0');
  done      <= '0';
  pass      <= '0';
end architecture rtl;
