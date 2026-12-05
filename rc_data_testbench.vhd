-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : IO filter testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- read trace data and convert to cap file format
--------------------------------------------------------------------------------

library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.math_real.all;
use STD.textio.all;
use WORK.util.all;

entity rc_data_testbench is
  generic (
    test_in_filename  : string  := "trace_reader.dat";  -- input trace data
    test_out_filename : string  := "rc_data.cap";  -- filename for output data
    seed              : integer := 1);  -- seed for noise generation
end;

architecture impl of rc_data_testbench is
  signal eod   : std_logic := '0';      -- End of data signal from trace reader
  signal dcf_r : std_logic := '0';      -- raw dcf data from trace reader
  signal msf_r : std_logic := '0';      -- raw msf data from trace reader
begin

  uut : entity work.trace_reader
    generic map (trace_filename => test_in_filename)
    port map (
      eod   => eod,
      dcf_r => dcf_r,
      msf_r => msf_r);


  --------------------------------------------------------------------------------
  -- write_out: write out results to cap file which can be viewed with python
  -- plotcap script
  --------------------------------------------------------------------------------
  write_out : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, test_out_filename, write_mode);
    write(data_line, string'("#dcf_r msf_r time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait on eod, dcf_r, msf_r;
      write(data_line, dcf_r);
      write(data_line, ' ');
      write(data_line, msf_r);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;
    file_close(data_file);
    wait;
  end process;

end;
