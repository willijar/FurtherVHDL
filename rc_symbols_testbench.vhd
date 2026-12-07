-- SPDX-FileCopyrightText: 2025-2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
-- SPDX-License-Identifier: GPL-3.0-or-later
--------------------------------------------------------------------------------
-- Title:        : rc_symbols testbench
-- Project       : FurtherVHDL practical
-- Author        : John A.R. Williams
-- Copyright     : 2025 Dr. J.A.R. Williams
--------------------------------------------------------------------------------
-- Purpose :
-- Test rc_symbols entity, reading captured data from a data file and output
-- results to a cap file
--------------------------------------------------------------------------------
library IEEE;

use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use STD.textio.all;
use WORK.util.all;

entity rc_symbols_testbench is
  generic (
    test_in_filename  : string    := "rc_sample.cap";   -- input test data
    test_out_filename : string    := "rc_symbols.cap";  -- filename for output data
    clk_freq          : frequency := SIM_CLK_FREQ;  -- system clock frequency
    seed              : integer   := 1);            -- random seed
end;

architecture impl of rc_symbols_testbench is
  shared variable checks : checker;      -- counts the checks and failures

  -- What was broadcast: the capture in rc_data.cap was recorded on Wednesday
  -- 30 September 2015 (British Summer Time). The bits after the minute marker
  -- at about FIRST_MARKER give the time 19:50, the next minute 19:51, and so on.
  constant FIRST_MARKER : time := 25 sec;

  -- MSF A bits for the minute starting at 19:50 + mins
  function msf_a(mins : natural) return std_logic_vector is
    variable a : std_logic_vector(0 to 59) := (others => '0');
    constant M : natural := 50 + mins;
  begin
    a(17 to 24) := "00010101";                                       -- year 15
    a(25 to 29) := "01001";                                          -- month 09
    a(30 to 35) := "110000";                                         -- day 30
    a(36 to 38) := "011";                                            -- Wednesday
    a(39 to 44) := "011001";                                         -- hour 19
    a(45 to 47) := std_logic_vector(to_unsigned(M / 10, 3));         -- minute tens
    a(48 to 51) := std_logic_vector(to_unsigned(M mod 10, 4));       -- minute units
    a(53 to 58) := "111111";                                         -- minute identifier
    return a;
  end function;

  -- MSF B bits 17 to 59 for those A bits (bits 1 to 16 carry DUT1, which is not checked)
  function msf_b(a : std_logic_vector(0 to 59)) return std_logic_vector is
    variable b : std_logic_vector(0 to 59) := (others => '0');
  begin
    b(54) := not (xor a(17 to 24));                                  -- odd parity: year
    b(55) := not (xor a(25 to 35));                                  -- month and day
    b(56) := not (xor a(36 to 38));                                  -- day of week
    b(57) := not (xor a(39 to 51));                                  -- hour and minute
    b(58) := '1';                                                    -- British Summer Time
    return b;
  end function;

  -- DCF77 bits for the minute starting at 20:50 + mins CEST, the frame after the minute gap at
  -- about DCF_FIRST_GAP + 60 s * mins. Digits are BCD, least significant bit first; bits 1 to
  -- 15 (weather and call bit) are not checked.
  constant DCF_FIRST_GAP : time := 25 sec;
  function dcf_bits(mins : natural) return std_logic_vector is
    variable d : std_logic_vector(0 to 58) := (others => '0');
    constant M : natural := 50 + mins;
    function lsb_first(v : natural; n : positive) return std_logic_vector is
      variable r : std_logic_vector(0 to n-1);
    begin
      for i in 0 to n-1 loop
        r(i) := '1' when (v / 2**i) mod 2 = 1 else '0';
      end loop;
      return r;
    end function;
  begin
    d(17 to 18) := "10";                                             -- CEST
    d(20)       := '1';                                              -- start of time
    d(21 to 24) := lsb_first(M mod 10, 4);                           -- minute units
    d(25 to 27) := lsb_first(M / 10, 3);                             -- minute tens
    d(28)       := xor d(21 to 27);                                  -- even parity: minute
    d(29 to 34) := "000001";                                         -- hour 20
    d(35)       := xor d(29 to 34);                                  -- even parity: hour
    d(36 to 41) := "000011";                                         -- day 30
    d(42 to 44) := "110";                                            -- Wednesday
    d(45 to 49) := "10010";                                          -- month 09
    d(50 to 57) := "10101000";                                       -- year 15
    d(58)       := xor d(36 to 57);                                  -- even parity: date
    return d;
  end function;
  constant T_SAMPLE : time := 100 ms;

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

begin

  dcf_symbols_uut : entity WORK.dcf_symbols
    generic map (clk_freq => clk_freq)
    port map (
      clk => clk,
      rst => rst,
      di  => dcf_do,
      tri => dcf_tro,
      si  => dcf_so,
      wr  => dcf_wr,
      lvl => dcf_lvl,
      mgo => dcf_mgo,
      bo  => dcf_bo,
      eo  => dcf_eo);

  uut : entity WORK.msf_symbols
    generic map (clk_freq => clk_freq)
    port map (
      clk => clk,
      rst => rst,
      di  => msf_do,
      tri => msf_tro,
      si  => msf_so,
      wr  => msf_wr,
      lvl => msf_lvl,
      mmo => msf_mmo,
      bao => msf_ao,
      bbo => msf_bo,
      eo  => msf_eo);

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
          string'("* RC Symbols Testbench  *") & LF &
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
    wait for 1 us;                      -- let the test processes make their final checks
    checks.summary("RC symbols testbench");
    wait;
  end process;

--------------------------------------------------------------------------------
-- read_data: read test data from file
--------------------------------------------------------------------------------
  read_data : process
    file data_file       : text;
    variable data_line   : line;
    variable dcf_do_var  : byte;
    variable dcf_tro_var : std_logic;
    variable dcf_so_var  : std_logic;
    variable msf_do_var  : byte;
    variable msf_tro_var : std_logic;
    variable msf_so_var  : std_logic;
    variable t_var       : time;
  begin
    file_open(data_file, test_in_filename, read_mode);
    readline(data_file, data_line);     -- ignore header line
    while not endfile(data_file) loop
      readline(data_file, data_line);
      hread(data_line, dcf_do_var);
      read(data_line, dcf_so_var);
      read(data_line, dcf_tro_var);
      hread(data_line, msf_do_var);
      read(data_line, msf_so_var);
      read(data_line, msf_tro_var);
      read(data_line, t_var);
      if t_var > now then
        wait for t_var - now;
      end if;
      dcf_do  <= dcf_do_var;
      dcf_tro <= dcf_tro_var;
      dcf_so  <= dcf_so_var;
      msf_do  <= msf_do_var;
      msf_tro <= msf_tro_var;
      msf_so  <= msf_so_var;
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
    write(data_line, string'("#dcf_wr dcf_lvl dcf_mgo dcf_bo dcf_eo msf_wr msf_lvl msf_mmo msf_ao msf_bo msf_eo time"));
    writeline(data_file, data_line);
    while eod = '0' loop
      wait on eod, dcf_wr, dcf_lvl, dcf_mgo, dcf_bo, dcf_eo, msf_wr, msf_lvl, msf_mmo, msf_ao, msf_bo, msf_eo;
      write(data_line, dcf_wr);
      write(data_line, ' ');
      hwrite(data_line, dcf_lvl);
      write(data_line, ' ');
      write(data_line, dcf_mgo);
      write(data_line, ' ');
      write(data_line, dcf_bo);
      write(data_line, ' ');
      write(data_line, dcf_eo);
      write(data_line, ' ');

      write(data_line, msf_wr);
      write(data_line, ' ');
      hwrite(data_line, msf_lvl);
      write(data_line, ' ');
      write(data_line, msf_mmo);
      write(data_line, ' ');
      write(data_line, msf_ao);
      write(data_line, ' ');
      write(data_line, msf_bo);
      write(data_line, ' ');
      write(data_line, msf_eo);
      write(data_line, ' ');

      write(data_line, now, unit => us);
      writeline(data_file, data_line);
    end loop;

    file_close(data_file);
    wait;
  end process;

--------------------------------------------------------------------------------
-- msf_test_proc: check the msf symbols against what was broadcast
--   - symbols arrive once a second, and minute markers 60 seconds apart
--   - every symbol not flagged as an error (eo) has the right A and B bits
--------------------------------------------------------------------------------
  msf_test_proc : process(clk)
    variable second       : integer := -1;  -- second within the minute; -1 before the first marker
    variable mins      : integer := 0;   -- minutes since 19:50
    variable last_wr   : time    := 0 ns;
    variable marker_t  : time    := 0 ns;  -- time of the last minute marker
    variable a, b      : std_logic_vector(0 to 59);
    variable n_symbols : natural := 0;
    variable n_flagged : natural := 0;
    variable l         : line;
  begin
    if rising_edge(clk) then
      if eod = '1' and n_symbols > 0 then
        write(l, string'("MSF symbols: ") & integer'image(n_symbols) & " written, "
              & integer'image(n_flagged) & " flagged as errors");
        writeline(output, l);
        checks.check(n_flagged * 10 <= n_symbols, integer'image(n_flagged) & " of "
                     & integer'image(n_symbols) & " MSF symbols were flagged as errors (eo): more than"
                     & " 10%, so most were never checked");
        n_symbols := 0;                   -- report once
      elsif rst = '0' and msf_wr = '1' then
        n_symbols := n_symbols + 1;
        if last_wr > 0 ns and now - last_wr < 1.5 sec then
          checks.check(abs(now - last_wr - 1 sec) <= 2 * MAX_JITTER,
                       "symbols " & mstime(now - last_wr) & " apart at " & mstime(now));
        end if;
        if msf_mmo = '1' and now > FIRST_MARKER - 5 sec then  -- minute marker: second 0
          if second >= 0 then
            checks.check(abs(now - marker_t - 60 sec) <= 2 * MAX_JITTER,
                         "minute marker " & mstime(now - marker_t) & " after the last one, at "
                         & mstime(now));
          end if;
          second   := 0;
          marker_t := now;
          mins := (now - FIRST_MARKER + 5 sec) / 60 sec;
          a    := msf_a(mins);
          b    := msf_b(a);
        elsif second >= 0 then
          second := (now - marker_t + 500 ms) / 1 sec;  -- seconds since the marker, even after a drop-out
          if msf_eo = '1' then
            n_flagged := n_flagged + 1;
          elsif second <= 59 then
            checks.check(msf_ao = a(second), "A bit of second " & integer'image(second) & " is "
                         & std_logic'image(msf_ao) & " at " & mstime(now));
            if second >= 17 then
              checks.check(msf_bo = b(second), "B bit of second " & integer'image(second) & " is "
                           & std_logic'image(msf_bo) & " at " & mstime(now));
            end if;
          end if;
        end if;
        last_wr := now;
      end if;
    end if;
  end process msf_test_proc;

--------------------------------------------------------------------------------
-- dcf_test_proc: check the DCF77 symbols against what was broadcast
--   - symbols arrive once a second, and minute gaps 60 seconds apart
--   - every symbol not flagged as an error (eo) has the bit that was broadcast
--   - no more than 10% of the symbols are flagged
--   (symbols during the drop-out, and for 2 s after it, are not checked)
--------------------------------------------------------------------------------
  dcf_test_proc : process(clk)
    variable second    : integer := -1;  -- second of the minute (-1: before the first gap)
    variable last_wr   : time    := 0 ns;
    variable gap_t     : time    := 0 ns;  -- time of the last minute gap
    variable d         : std_logic_vector(0 to 58);
    variable n_symbols : natural := 0;
    variable n_flagged : natural := 0;
    variable l         : line;
  begin
    if rising_edge(clk) then
      if eod = '1' and n_symbols > 0 then
        write(l, string'("DCF symbols: ") & integer'image(n_symbols) & " written, "
              & integer'image(n_flagged) & " flagged as errors");
        writeline(output, l);
        checks.check(n_flagged * 10 <= n_symbols, integer'image(n_flagged) & " of "
                     & integer'image(n_symbols) & " DCF symbols were flagged as errors (eo): more than"
                     & " 10%, so most were never checked");
        n_symbols := 0;                   -- report once
      elsif rst = '0' and dcf_wr = '1' and (now < DROPOUT_PERIOD.start or now > DROPOUT_PERIOD.stop + 2 sec) then
        -- symbols are not checked while the signal is lost
        n_symbols := n_symbols + 1;
        if last_wr > 0 ns and now - last_wr < 1.5 sec then
          checks.check(abs(now - last_wr - 1 sec) <= 2 * MAX_JITTER,
                       "DCF symbols " & mstime(now - last_wr) & " apart at " & mstime(now));
        end if;
        if dcf_eo = '1' then
          n_flagged := n_flagged + 1;
        elsif dcf_mgo = '1' and now > DCF_FIRST_GAP - 5 sec then  -- minute gap: second 59
          if second >= 0 then
            checks.check(abs(now - gap_t - 60 sec) <= 2 * MAX_JITTER,
                         "DCF minute gap " & mstime(now - gap_t) & " after the last one, at "
                         & mstime(now));
          end if;
          second := 0;
          gap_t  := now;
          d      := dcf_bits((now - DCF_FIRST_GAP + 30 sec) / 60 sec);
        elsif second >= 0 then
          second := (now - gap_t + 500 ms) / 1 sec - 1;  -- bit number, even after a drop-out
          if second = 0 or (second >= 16 and second <= 58) then
            checks.check(dcf_bo = d(second), "DCF bit of second " & integer'image(second) & " is "
                         & std_logic'image(dcf_bo) & " at " & mstime(now));
          end if;
        end if;
        last_wr := now;
      end if;
    end if;
  end process dcf_test_proc;

end;
