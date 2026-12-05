-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Author        : John A.R. Williams (based on work of Marc Eberhard)
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- entity/architecture pair to read MSF and DCF time signal data from a 
-- hexadecimal encoded, space delimited, text data file containing
-- timestamp in ps, channel id (0 for msf or 1 for dcf), value byte
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use STD.textio.all;
use WORK.util.all;

entity trace_reader is
  generic (
    trace_filename : string := "trace_reader.dat";  -- input data
    gate_delay     : time   := 0.1 ns);             -- simulated gate delay
  port (
    eod   : out std_logic := '0';                   -- end of data flag
    dcf_r : out std_logic := '0';                   -- dcf data
    msf_r : out std_logic := '0');                  -- msf data
end;

architecture impl of trace_reader is
begin

--------------------------------------------------------------------------------
-- read and parse data a line at a time from file
--------------------------------------------------------------------------------
  process
    file data          : text;
    variable data_line : line;

    variable ts_var         : std_logic_vector(63 downto 0);
    variable id_var         : byte;
    variable value_var      : byte;
    variable sig            : std_logic;
    variable t0, t1, t2, t3 : integer;
    variable t_var          : time;
    variable t_base         : time := 1 ns;
  begin
    file_open(data, trace_filename, read_mode);

    while not endfile(data) loop
      readline(data, data_line);
      hread(data_line, ts_var);         -- time stamp in ns (64 bit value)
      hread(data_line, id_var);         -- channel id (byte)
      hread(data_line, value_var);      -- value (byte)

-- 32 bit integers lose precision so don't do this
-- t_var := to_integer(unsigned(ts_var) / to_unsigned(1000, 64)) * 1 us;
      t3    := to_integer(unsigned(ts_var(63 downto 48)));
      t2    := to_integer(unsigned(ts_var(47 downto 32)));
      t1    := to_integer(unsigned(ts_var(31 downto 16)));
      t0    := to_integer(unsigned(ts_var(15 downto 0)));
      -- t_var := (t3 * 281474976710656 ns) + (t2 * 4294967296 ns) + (t1 * 65536 ns) + (t0 * 1 ns);
      --don't use top 8 bits as it exceeds physical literal range and isn't needed
      -- as we only go uo to 270 sec
      t_var := (65536 ns * 65536 * t2) + (65536 ns * t1) + (1 ns * t0);  -- 2**32 ns, kept within 32-bit literals

      if t_var > now then
        wait for t_var - now;
      end if;

      for i in id_var'low to id_var'high loop
        case to_integer(unsigned(id_var)) is
          when 16#00# => msf_r <= value_var(i) after i * 1 ns;
          when 16#01# => dcf_r <= value_var(i) after i * 1 ns;
          when others =>
            assert false report "Unknown event ID 0x" & to_hstring(id_var) severity failure;
        end case;
      end loop;
    end loop;

    file_close(data);
    eod <= '1';
    wait;
  end process;

end;
