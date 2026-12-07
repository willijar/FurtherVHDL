-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title     : ip_filter entity/architecture pair
-- Project   : FurtherVHDL practical
-- Author    : John A.R. Williams
-- Copyright : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose:
-- Generate a reset signal for a minimum number of clock cycles
-- at startup and from a button, dissasserting synchronously
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use work.util.all;

entity reset_logic is
  generic (rst_cycles : integer := 4);  -- no cycles to hold reset
  port (
    clk : in  std_logic;                -- clock
    en  : in  std_logic;                -- asynchronous reset in
    rst : out std_logic := '1');        -- reset out with syncronous dissassert
end;

architecture impl of reset_logic is
  constant N   : integer                := n_bits(rst_cycles);
  signal count : unsigned(N-1 downto 0) := to_unsigned(rst_cycles-1, N);
begin

  process(clk, en)                      -- en is an asynchronous reset
  begin
    if en = '1' then
      count <= to_unsigned(rst_cycles-1, N);
      rst   <= '1';
    elsif rising_edge(clk) then
      if count = 0 then
        rst <= '0';
      else
        count <= count-1;
      end if;
    end if;
  end process;

end;
