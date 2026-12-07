-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : dcf_decode testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Test the dcf_decode entity on the captured DCF77 signal: read the symbols
-- from rc_symbols.cap, write the decoded time to dcf_decode.cap, and check
-- every time marked valid against the time that was broadcast.
-- dcf_decode_unit_testbench tests minutes with errors, which the capture lacks.
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use STD.textio.all;
use WORK.util.all;

entity dcf_decode_testbench is
  generic (
    test_in_filename  : string    := "rc_symbols.cap";  -- input test data
    test_out_filename : string    := "dcf_decode.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;  -- system clock frequency
    seed              : integer   := 1);            -- random seed
end;

architecture impl of dcf_decode_testbench is
  shared variable checks : checker;     -- counts the checks and failures

  -- What was broadcast: the capture was recorded on 30 September 2015, at the
  -- same moment as the MSF signal. DCF77 sends German summer time (CEST), one
  -- hour ahead of the UK's BST: the first complete minute gives 20:50 at about
  -- FIRST_TIME, then one minute later for each 60 s of the capture.
  constant FIRST_TIME : time := 85 sec;

  signal eod : std_logic := '0';
  signal clk : std_logic := '0';
  signal rst : std_logic := '0';

  signal dcf_do  : byte      := BYTE_NULL;
  signal dcf_tro : std_logic := '0';
  signal dcf_so  : std_logic := '0';
  signal dcf_wr  : std_logic := '0';
  signal dcf_lvl : byte      := (others => 'X');
  signal dcf_mgo : std_logic := 'X';
  signal dcf_bo  : std_logic := 'X';
  signal dcf_eo  : std_logic := 'X';

  signal msf_do  : byte      := BYTE_NULL;
  signal msf_tro : std_logic := '0';
  signal msf_so  : std_logic := '0';
  signal msf_wr  : std_logic := '0';
  signal msf_lvl : byte      := (others => 'X');
  signal msf_mmo : std_logic := 'X';
  signal msf_ao  : std_logic := 'X';
  signal msf_bo  : std_logic := 'X';
  signal msf_eo  : std_logic := 'X';

  -- bcd representations of time components
  signal year   : bcd_digit_vector(1 downto 0);
  signal month  : bcd_digit_vector(1 downto 0);
  signal day    : bcd_digit_vector(1 downto 0);
  signal hour   : bcd_digit_vector(1 downto 0);
  signal minute : bcd_digit_vector(1 downto 0);
  signal valid  : std_logic := '0';
begin

  uut : entity WORK.dcf_decode
    generic map (clk_freq => clk_freq)
    port map(
      clk    => clk,
      rst    => rst,
      wr     => dcf_wr,
      mm     => dcf_mgo,
      ba     => dcf_bo,
      er     => dcf_eo,
      year   => year,
      month  => month,
      day    => day,
      hour   => hour,
      minute => minute,
      valid  => valid);

--------------------------------------------------------------------------------
-- clkgen: generate clock signal until eod
--------------------------------------------------------------------------------
  clkgen : process
    constant CLK_PERIOD : time := (1 sec)/(clk_freq/1 Hz);
  begin
    while eod = '0' loop
      clk <= '0';
      wait for CLK_PERIOD/2;
      clk <= '1';
      wait for CLK_PERIOD/2;
    end loop;
    wait;
  end process;

--------------------------------------------------------------------------------
-- rstgen: generate reset signal
--------------------------------------------------------------------------------
  rstgen : process
  begin
    rst <= '1';
    wait for 150 ms;
    wait until rising_edge(clk);        -- disassert synchronously
    rst <= '0';
    wait;
  end process;

--------------------------------------------------------------------------------
-- progress_report: print out progress to terminal
--------------------------------------------------------------------------------
  progress_report : process
    variable t : time := now;
    variable l : line;
  begin
    write(l, LF & string'("* * * * * * * * * * * * *") & LF &
          string'("* DCF Decode Testbench  *") & LF &
          string'("* * * * * * * * * * * * *"));
    writeline(output, l);
    while eod = '0' loop
      wait until rising_edge(clk);
      if (now - t >= 10 sec) then
        write(l, string'("--- "));
        write(l, integer(now / 1 sec), right, 3);
        write(l, string'(" sec ---"));
        writeline(output, l);
        t := t + 10 sec;
      end if;
    end loop;
    checks.summary("DCF decode testbench");
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read test data from file
--------------------------------------------------------------------------------
  process
    file data_file                              : text;
    variable data_line                          : line;
    variable dcf_lvl_var, msf_lvl_var           : byte;
    variable dcf_wr_var, msf_wr_var             : std_logic;
    variable dcf_mgo_var, msf_mmo_var           : std_logic;
    variable dcf_bo_var, msf_ao_var, msf_bo_var : std_logic;
    variable dcf_eo_var, msf_eo_var             : std_logic;
    variable t_var                              : time;
  begin
    file_open(data_file, test_in_filename, read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop   -- reade dala lines unfil eof
      readline(data_file, data_line);
      -- parse line into into variables
      read(data_line, dcf_wr_var);
      hread(data_line, dcf_lvl_var);
      read(data_line, dcf_mgo_var);
      read(data_line, dcf_bo_var);
      read(data_line, dcf_eo_var);
      read(data_line, msf_wr_var);
      hread(data_line, msf_lvl_var);
      read(data_line, msf_mmo_var);
      read(data_line, msf_ao_var);
      read(data_line, msf_bo_var);
      read(data_line, msf_eo_var);
      -- read time and wait until then before setting signals
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      dcf_wr  <= dcf_wr_var;
      dcf_lvl <= dcf_lvl_var;
      dcf_mgo <= dcf_mgo_var;
      dcf_bo  <= dcf_bo_var;
      dcf_eo  <= dcf_eo_var;
      msf_wr  <= msf_wr_var;
      msf_lvl <= msf_lvl_var;
      msf_mmo <= msf_mmo_var;
      msf_ao  <= msf_ao_var;
      msf_bo  <= msf_bo_var;
      msf_eo  <= msf_eo_var;
    end loop;
    file_close(data_file);
    eod <= '1';
    wait;
  end process;

--------------------------------------------------------------------------------
-- write_out: write out results to a cap file
--------------------------------------------------------------------------------
  write_out : process
    file data_file     : text;
    variable data_line : line;
  begin
    file_open(data_file, test_out_filename, write_mode);
    write(data_line, string'("#year month day hour minute valid time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      hwrite(data_line, year);
      write(data_line, ' ');
      hwrite(data_line, month);
      write(data_line, ' ');
      hwrite(data_line, day);
      write(data_line, ' ');
      hwrite(data_line, hour);
      write(data_line, ' ');
      hwrite(data_line, minute);
      write(data_line, ' ');
      write(data_line, valid);
      write(data_line, ' ');
      write(data_line, now, unit => us);
      writeline(data_file, data_line);
      wait on eod, year, month, day, hour, minute, valid;
    end loop;
    file_close(data_file);
    wait;
  end process;


--------------------------------------------------------------------------------
-- dcf_test_proc: every time marked valid must be the time that was broadcast,
-- and at least one minute must be decoded
--------------------------------------------------------------------------------
  dcf_test_proc : process
    variable mins      : integer;
    variable n_decoded : natural := 0;
    variable l         : line;
  begin
    wait until rising_edge(valid) or minute'event or eod = '1';
    if eod = '1' then
      checks.check(n_decoded > 0, "no minutes were decoded");
      write(l, string'("DCF decode: ") & integer'image(n_decoded) & " minutes decoded");
      writeline(output, l);
      wait;
    end if;
    if valid = '1' then
      wait for 0 ns;                      -- let all the outputs update
      mins := (now - FIRST_TIME + 30 sec) / 60 sec;
      n_decoded := n_decoded + 1;
      checks.check(year(1) = 1 and year(0) = 5 and month(1) = 0 and month(0) = 9
                   and day(1) = 3 and day(0) = 0 and hour(1) = 2 and hour(0) = 0
                   and to_integer(minute(1)) * 10 + to_integer(minute(0)) = 50 + mins,
                   "decoded a wrong time at " & mstime(now) & ": expected 2015-09-30 20:"
                   & integer'image(50 + mins));
    end if;
  end process dcf_test_proc;

end;

