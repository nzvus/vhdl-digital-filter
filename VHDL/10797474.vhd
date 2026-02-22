----------------------------------------------------------------------------------
-- University: Polytechnic University of Milan 
-- Student: 982563 (Dino Ambrogio Onorati)
-- CP: 10797474
--
-- Create Date:  16/03/2025
-- Design Name: MegaFlipFlopper ;)
-- Module Name: project_reti_logiche
-- Project Name: Digital Logic Networks Project
-- Target Devices: Xilinx Artix-7 (xc7a200tsbg484-1)
-- Tool Versions: Vivado 2016.4
-- Description: VHDL implementation of a digital filter for data processing with
--              configurable filter orders (3 or 5) and memory interface.
-- 
-- Dependencies: IEEE libraries for standard logic and numeric operations
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Working Module over:
--      >Behavioral Functional Simulation  
--      >Post-Synthesis Functional Simulation 
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity project_reti_logiche is
    port (
        i_clk       : in  std_logic;
        i_rst       : in  std_logic;
        i_start     : in  std_logic;
        i_add       : in  std_logic_vector(15 downto 0);
        
        o_done      : out std_logic;
        
        o_mem_addr  : out std_logic_vector(15 downto 0);
        i_mem_data  : in  std_logic_vector(7 downto 0);
        o_mem_data  : out std_logic_vector(7 downto 0);
        o_mem_we    : out std_logic;
        o_mem_en    : out std_logic
    );
end project_reti_logiche;

architecture Structural of project_reti_logiche is
    -- Controller component
    component controller is
        port (
            i_clk           : in  std_logic;
            i_rst           : in  std_logic;
            i_start         : in  std_logic;
            i_add           : in  std_logic_vector(15 downto 0);
            
            o_done          : out std_logic;
            
            o_mem_addr      : out std_logic_vector(15 downto 0);
            i_mem_data      : in  std_logic_vector(7 downto 0); -- Just for the 3 initial bytes
            o_mem_we        : out std_logic;
            o_mem_en        : out std_logic;
            -- Controller-Datapath Interaction Ports
            o_count         : out unsigned(15 downto 0); -- Passing Counter for Output logic
            o_data_size     : out std_logic_vector(15 downto 0); -- Passing Data Size for Output logic
            o_data_en       : out std_logic; -- Enables datapath ShiftRegisters
            o_filter_type   : out std_logic
        );
    end component;
    
    -- Datapath component
    component datapath is
        port (
            i_clk           : in  std_logic;
            i_rst           : in  std_logic; 
            
            i_mem_data      : in  std_logic_vector(7 downto 0);
            o_mem_data      : out std_logic_vector(7 downto 0);
            -- Controller-Datapath Interaction Ports
            i_count         : in  unsigned(15 downto 0); 
            i_data_size     : in  std_logic_vector(15 downto 0);
            i_data_en       : in  std_logic; -- Enables datapath ShiftRegisters
            i_filter_type   : in  std_logic -- Select Normalization method
        );
    end component;
    -- Internal signals
    signal count         : unsigned(15 downto 0);
    signal data_size     : std_logic_vector(15 downto 0);
    signal data_en       : std_logic;
    signal filter_type   : std_logic;
begin
    -- Controller instantiation with explicit port mapping
    CTRL: controller port map (
        i_clk           => i_clk,
        i_rst           => i_rst,
        i_start         => i_start,
        i_add           => i_add,
        o_done          => o_done,
        o_mem_addr      => o_mem_addr,
        i_mem_data      => i_mem_data,
        o_mem_we        => o_mem_we,
        o_mem_en        => o_mem_en,
        o_count         => count,
        o_data_size     => data_size,
        o_data_en       => data_en,
        o_filter_type   => filter_type);
    -- Datapath instantiation with explicit port mapping
    DP: datapath port map (
        i_clk           => i_clk,
        i_rst           => i_rst,
        i_mem_data      => i_mem_data,
        o_mem_data      => o_mem_data,
        i_count         => count,
        i_data_size     => data_size,
        i_data_en       => data_en,
        i_filter_type   => filter_type);
end Structural;

-- Controller entity
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity controller is
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        i_start         : in  std_logic;
        i_add           : in  std_logic_vector(15 downto 0);
        
        o_done          : out std_logic;
        
        o_mem_addr      : out std_logic_vector(15 downto 0);
        i_mem_data      : in  std_logic_vector(7 downto 0);
        o_mem_we        : out std_logic;
        o_mem_en        : out std_logic;
        -- Controller-Datapath Interaction Ports
        o_count         : out unsigned(15 downto 0); -- Passing Counter for Output logic
        o_data_size     : out std_logic_vector(15 downto 0); -- Passing Data Size for Output logic
        o_data_en       : out std_logic; -- Enables datapath ShiftRegisters
        o_filter_type   : out std_logic
    );
end controller;

architecture Behavioral of controller is
    -- FSM states definition
    type state_type is (IDLE, READ_SIZE, READ_TYPE, READ_FILTER, READ_DATA, WRITE_DATA, DONE);
    signal next_state, current_state: state_type;
    -- Register Signals for memory management:
    signal data_size   : std_logic_vector(15 downto 0);
    signal filter_type : std_logic;
    -- Counter signals for state logic and address assignment
    signal count      : unsigned(15 downto 0);
    signal counter_en : std_logic;
    signal counter_rst: std_logic;
begin

    counter: process(i_clk, i_rst, counter_rst)-- Counter Register in order to prevent Latches --SEQUENTIAL PROCESS (minimal sensitivity list)
    begin 
        if i_rst = '1' or counter_rst = '1' then
            count <= to_unsigned(1, 16); -- Reset to one instead of zero to simplify its usage    
        elsif rising_edge(i_clk) then
            if counter_en = '1' then
                count <= count + 1;
            end if;
        end if;
    end process;
    
    data_size_reg: process(i_clk, i_rst)-- Data_size Register in order to prevent Latches --SEQUENTIAL PROCESS (minimal sensitivity list)
    begin
        if i_rst = '1' then
            data_size <= (others => '0');
        elsif rising_edge(i_clk) then
            if current_state = READ_SIZE then
                if count = 1 then
                    data_size(15 downto 8) <= i_mem_data; -- Read K1
                else
                    data_size(7 downto 0) <= i_mem_data; -- Read K2      
                end if;
            end if;
        end if;
    end process;  
    
    filter_type_reg: process(i_clk, i_rst)-- Filter_type Register in order to prevent Latches --SEQUENTIAL PROCESS (minimal sensitivity list)
    begin
        if i_rst = '1' then
            filter_type <= '0';  -- Default reset value on reset
        elsif rising_edge(i_clk) then
            -- Only update when in the specific state you want
            if current_state = READ_TYPE then
                filter_type <= i_mem_data(0);  -- Set only in this specific state
            end if;
            -- In all other states/conditions, filter_type maintains its previous value
        end if;
    end process;    
    
    -- State Register
    state_reg: process(i_clk, i_rst) --SEQUENTIAL PROCESS (minimal sensitivity list)
    begin
        if i_rst = '1' then
            current_state <= IDLE;         
        elsif rising_edge(i_clk) then
            current_state <= next_state;
        end if;
    end process;
    -- Mapping signals to outputs 
    o_count <= count;
    o_data_size <= data_size;
    o_filter_type <= filter_type;
    -- Since the datapath module handles data processing, the controller can be implemented clearly and simply using a state-based approach. 
    -- Therefore, a single process is more than enough to implement both the next-state logic and output logic.
    FSM: process(current_state, i_start, i_mem_data, count, i_add, data_size, filter_type) --COMBINATIONAL PROCESS (minimal sensitivity list)
    begin 
        -- Default assignments to prevent latches
        o_done <= '0';
        o_mem_we <= '0';
        o_mem_en <= '0';
        o_mem_addr <= (others => '0');
        o_data_en <= '0';
        counter_en <= '0';
        counter_rst <= '0';
        next_state <= current_state; -- Default to current state
        
        case current_state is
            when IDLE =>
                o_mem_addr <= i_add; -- Initializing reading address for next state
                counter_rst <= '1'; -- Restart Counter to 1
                if i_start = '1' then -- Enabling reading and counting
                    o_mem_en <= '1'; 
                    counter_en <= '1'; 
                    next_state <= READ_SIZE;
                else -- Remain idle
                    o_mem_en <= '0';
                    counter_en <= '0';
                    next_state <= IDLE;
                end if;
            
            when READ_SIZE => -- Enabling data_size_reg process (initial count = 1)
                o_mem_en <= '1';
                counter_en <= '1';
                o_mem_addr <= std_logic_vector(unsigned(i_add) + count); -- Update address via counter for next state
                if count = 1 then -- Read K2 in data_size_reg process
                    next_state <= READ_SIZE;
                else -- Go ahead
                    next_state <= READ_TYPE;                
                end if;

            when READ_TYPE => -- Enabling filter_type_reg process (initial count = 3)
                o_mem_en <= '1';
                counter_en <= '1';
                if i_mem_data(0) = '0' then 
                    o_mem_addr <= std_logic_vector(unsigned(i_add) + count); -- Ord3 filter address for next state
                else
                    o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 7); -- Ord5 filter address for next state
                end if;
                next_state <= READ_FILTER; 
                
            when READ_FILTER => -- (initial count = 4)
                o_mem_en <= '1';
                counter_en <= '1';
                o_data_en <= '1'; -- Enabling datapath ShiftRegisters
                if filter_type = '0' then -- If Ord3 filter
                    if count = 10 then -- Go ahead to data reading phase
                        o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 7);
                        next_state <= READ_DATA;
                    else -- Continue reading Ord3 filter
                        o_mem_addr <= std_logic_vector(unsigned(i_add) + count);
                        next_state <= READ_FILTER;
                    end if;
                else -- If Ord5 filter
                    o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 7);
                    if count = 10 then -- Go ahead to data reading phase
                        next_state <= READ_DATA;
                    else -- Continue reading Ord5 filter
                        next_state <= READ_FILTER;
                    end if;                
                end if; 
                
            when READ_DATA => -- (initial count = 11)
                o_mem_en <= '1';
                counter_en <= '1'; 
                o_data_en <= '1'; -- Enabling datapath ShiftRegisters
                o_mem_we <= '0'; -- Default Assignment to prevent latches
                if count < 15 then -- Read 4 times until count = 15
                    o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 7); -- Assign Reading address for next state
                    next_state <= READ_DATA;
                else -- Then start writing with a different offset (+2 + data_size instead of +7)
                    o_mem_we <= '1'; -- Enabling Ram writing
                    o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 2 + unsigned(data_size)); -- Assign Writing address for next state
                    next_state <= WRITE_DATA;
                end if;   
                
            when WRITE_DATA => 
                o_mem_en <= '1'; 
                counter_en <= '0'; -- Pausing counter
                o_mem_addr <= std_logic_vector(unsigned(i_add) + count + 6); -- Assign Reading address for next state
                if count > unsigned(data_size) + 14 then -- When reaching the end of the reading sequence
                    next_state <= DONE;
                else -- Continue Reading\Writing Cycle
                    next_state <= READ_DATA;
                end if;
                 
            when DONE =>
                o_done <= '1';
                if i_start = '1' then -- Wait until is lowered
                    next_state <= DONE;
                else -- Restart
                    next_state <= IDLE;
                end if; 
        end case;     
    end process;
end Behavioral;

-- Datapath entity
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity datapath is
    port (
        i_clk            : in  std_logic;
        i_rst            : in  std_logic; 
        
        i_mem_data       : in  std_logic_vector(7 downto 0);
        o_mem_data       : out std_logic_vector(7 downto 0);  
        -- Controller-Datapath Interaction Ports
        i_count          : in  unsigned(15 downto 0);
        i_data_size      : in  std_logic_vector(15 downto 0);
        i_data_en        : in  std_logic; -- Enables datapath ShiftRegisters
        i_filter_type    : in  std_logic
    );
end datapath;  
architecture Structural of datapath is
    -- Component declarations
    component ShiftRegister is Port (  -- For Filters\Data Storing
            input  : in  std_logic_vector(7 downto 0);
            clock,reset,enable  : in  std_logic;
            out0,out1,out2,out3,out4,out5,out6   : out std_logic_vector(7 downto 0));
    end component;  
    component MulToAdd is Port ( -- For non_normalized result
            filt0,filt1,filt2,filt3,filt4,filt5,filt6 : in  std_logic_vector(7 downto 0);
            reg0,reg1,reg2,reg3,reg4,reg5,reg6   : in  std_logic_vector(7 downto 0);
            output : out std_logic_vector(15 downto 0));
    end component; 
    component Normalizer is Port ( -- For final result
            input     : in  std_logic_vector(15 downto 0);
            selection : in  std_logic; -- Filter type
            output    : out std_logic_vector(7 downto 0));
    end component;  
    -- Internal signals
    signal temp_input   : std_logic_vector(7 downto 0);
    signal filt_en, buf_en : std_logic := '0';
    type bit_array is array(0 to 6) of std_logic_vector(7 downto 0);
    signal buf_coeff    : bit_array := (others => (others => '0'));
    signal filt_coeff   : bit_array := (others => (others => '0'));
    signal non_normalized : std_logic_vector(15 downto 0) := (others => '0'); 
begin
    temp_input <= (others => '0') when 
        (i_filter_type = '0' and (i_count = 4 or i_count = 10)) -- Ord3 policy (first and seventh coeff must be zero)
        or (i_count > unsigned(i_data_size) + 10) --End Sequence Zero Padding
        else i_mem_data; -- Pass coefficients to ShiftRegisters
    filt_en <= '1' when i_count < 11 and i_data_en = '1' else '0';    -- Enables Filter Storing       
    buf_en  <= '1' when i_count >10 and i_data_en = '1' else '0';    -- Enables Data Storing 
    --Components Instantiation
    SRFILTER: ShiftRegister port map(
        input => temp_input,
        clock => i_clk, reset => i_rst,enable => filt_en,
        out0 => filt_coeff(0), out1 => filt_coeff(1), out2 => filt_coeff(2), out3 => filt_coeff(3), out4 => filt_coeff(4), out5 => filt_coeff(5), out6 => filt_coeff(6)); 
    SRDATA: ShiftRegister port map(
        input  => temp_input,
        clock => i_clk, reset => i_rst,enable => buf_en,
        out0 => buf_coeff(0), out1 => buf_coeff(1), out2 => buf_coeff(2), out3 => buf_coeff(3), out4 => buf_coeff(4), out5 => buf_coeff(5), out6 => buf_coeff(6));  
    MTA: MulToAdd port map(
        filt0 => filt_coeff(0) ,filt1 => filt_coeff(1), filt2 => filt_coeff(2), filt3 => filt_coeff(3), filt4 => filt_coeff(4), filt5 => filt_coeff(5), filt6 => filt_coeff(6),
        reg0 => buf_coeff(0), reg1 => buf_coeff(1), reg2 => buf_coeff(2), reg3 => buf_coeff(3), reg4 => buf_coeff(4), reg5 => buf_coeff(5), reg6 => buf_coeff(6),
        output => non_normalized ); 
    NORM: Normalizer port map(input => non_normalized, selection => i_filter_type, output => o_mem_data); 
end Structural;
 
-- ShiftRegister 
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity ShiftRegister is -- FIFO policy
    Port ( 
        input  : in  std_logic_vector(7 downto 0);
        clock, reset, enable  : in  std_logic;
        out0,out1,out2,out3,out4,out5,out6   : out std_logic_vector(7 downto 0)
    );
end ShiftRegister; 
architecture Structural of ShiftRegister is
    component FlipFlop
        port ( 
            inp    : in  std_logic_vector(7 downto 0);
            clk, rst, enable  : in  std_logic;
            outp   : out std_logic_vector(7 downto 0)
        );
    end component; 
    -- Intermediate signals
    signal reg0, reg1, reg2, reg3, reg4, reg5, reg6: std_logic_vector(7 downto 0);
begin
    -- Pipeline of Flip-Flops (data flows from reg0 to reg6)
    FF0: FlipFlop port map(inp => input,clk => clock,rst => reset, enable => enable,outp => reg0);
    FF1: FlipFlop port map(inp => reg0,clk => clock,rst => reset,enable => enable,outp => reg1);
    FF2: FlipFlop port map(inp => reg1,clk => clock,rst => reset, enable => enable,outp => reg2);
    FF3: FlipFlop port map(inp => reg2,clk => clock,rst => reset,enable => enable,outp => reg3);
    FF4: FlipFlop port map(inp => reg3,clk => clock,rst => reset, enable => enable,outp => reg4);
    FF5: FlipFlop port map(inp => reg4,clk => clock,rst => reset,enable => enable,outp => reg5);
    FF6: FlipFlop port map(inp => reg5,clk => clock,rst => reset, enable => enable,outp => reg6); 
    -- Output mapping
    out0 <= reg6;  -- Oldest value
    out1 <= reg5;
    out2 <= reg4;
    out3 <= reg3;  
    out4 <= reg2;
    out5 <= reg1;
    out6 <= reg0;  -- Most recent value
end Structural;
-- 8 bit FlipFlop (maybe it's an improper use of this term, but the architectures resables the 1 bit FF )
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity FlipFlop is
    port ( 
        inp    : in  std_logic_vector(7 downto 0);
        clk, rst, enable  : in  std_logic; 
        outp   : out std_logic_vector(7 downto 0)
    );
end FlipFlop; 
architecture Behavioral of FlipFlop is
begin
    process(clk, rst)
    begin
        if rst = '1' then
            outp <= (others => '0');
        elsif rising_edge(clk) then
            if enable = '1' then
                outp <= inp;
            end if;
        end if;
    end process;
end Behavioral;

-- MulToAdd
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity MulToAdd is
    Port (
        filt0,filt1,filt2,filt3,filt4,filt5,filt6  : in  std_logic_vector(7 downto 0); 
        reg0,reg1,reg2,reg3,reg4,reg5,reg6     : in  std_logic_vector(7 downto 0); 
        output : out std_logic_vector(15 downto 0)
    );
end MulToAdd; 
architecture Structural of MulToAdd is
    -- Temporary signals for multiplication and sum results
    signal temp0, temp1, temp2, temp3, temp4, temp5, temp6 : signed(15 downto 0);
    signal sum : signed(15 downto 0);
begin
    -- Multiplications
    temp0 <= signed(filt0) * signed(reg0);
    temp1 <= signed(filt1) * signed(reg1);
    temp2 <= signed(filt2) * signed(reg2);
    temp3 <= signed(filt3) * signed(reg3);
    temp4 <= signed(filt4) * signed(reg4);
    temp5 <= signed(filt5) * signed(reg5);
    temp6 <= signed(filt6) * signed(reg6);   
    -- Sum of all products
    sum <= temp0 + temp1 + temp2 + temp3 + temp4 + temp5 + temp6;    
    output <= std_logic_vector(sum);
end Structural;

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity Normalizer is
    Port (
        input     : in  std_logic_vector(15 downto 0);
        selection : in  std_logic; -- Filter type
        output    : out std_logic_vector(7 downto 0)
    );
end Normalizer;
architecture Behavioral of Normalizer is
    signal result : signed(15 downto 0);
begin
    Normalizing_proc: process(input, selection)
        variable temp_input : signed(15 downto 0);
        variable shift4, shift6, shift8, shift10 : signed(15 downto 0);
        variable corr4, corr6, corr8, corr10 : signed(15 downto 0);
    begin
        temp_input := signed(input);
        -- Calculate each shift
        shift4 := shift_right(temp_input, 4);
        shift6 := shift_right(temp_input, 6);
        shift8 := shift_right(temp_input, 8);
        shift10 := shift_right(temp_input, 10);
        -- Initializing Correctiions to zero
        corr4 := (others => '0');
        corr6 := (others => '0');
        corr8 := (others => '0');
        corr10 := (others => '0');
        -- Determine corrections for each shift if the shifted value is negative
        if shift4(15) = '1' then 
            corr4 := to_signed(1, 16); 
        end if;
        if shift6(15) = '1' then 
            corr6 := to_signed(1, 16); 
        end if;
        if shift8(15) = '1' then 
            corr8 := to_signed(1, 16); 
        end if;
        if shift10(15) = '1' then 
            corr10 := to_signed(1, 16); 
        end if;
        -- Apply appropriate normalization based on filter selection
        if selection = '0' then  -- Filter order 3: 1/12 approximation
            result <= shift4 + corr4 + shift6 + corr6 + shift8 + corr8 + shift10 + corr10;
        else  -- Filter order 5: 1/60 approximation
            result <= shift6 + corr6 + shift10 + corr10;
        end if;
    end process;
    -- Saturation logic
    Saturation_proc: process(result)
    begin
        if result > 127 then
            output <= "01111111";  -- Saturate to +127
        elsif result < -128 then
            output <= "10000000";  -- Saturate to -128
        else
            output <= std_logic_vector(result(7 downto 0));
        end if;
    end process;
end Behavioral;