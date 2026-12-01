-- Generateur de debit en bauds programmable (section 5.4, tableau 2).
-- C'est un diviseur d'horloge : le modele comportemental est permis
-- (section 8). Il ne cree pas de nouvelle horloge : il produit deux
-- validations d'horloge d'un cycle de 100 MHz :
--   Tick8   : 8 fois par bit (BClkx8), toutes les 2 x div periodes, ce qui
--             donne la frequence 100 MHz / (2 x div) du tableau 2 ;
--   TickBit : une fois par bit (BClk), un Tick8 sur huit.
--   SEL  div    debit           SEL  div     debit
--   000  163    38400 (38344)   100  2604    2400
--   001  325    19200 (19231)   101  5208    1200
--   010  651    9600            110  10417   600
--   011  1302   4800            111  20833   300
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity generateur_baud is
    port (
        GClock    : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;                     -- reset global, actif a 0
        SEL       : in  STD_LOGIC_VECTOR(2 downto 0);  -- selecteur de debit (SCCR)
        Tick8     : out STD_LOGIC;                     -- BClkx8 (validation)
        TickBit   : out STD_LOGIC                      -- BClk (validation)
    );
end generateur_baud;

architecture comportemental of generateur_baud is
    signal limite : natural range 0 to 41665;
    signal compte : natural range 0 to 41665 := 0;
    signal huit   : natural range 0 to 7 := 0;
    signal t8     : STD_LOGIC;
begin

    -- Periode de Tick8 = 2 x div cycles : on compte de 0 a 2 x div - 1
    with SEL select
        limite <= 2 * 163   - 1 when "000",
                  2 * 325   - 1 when "001",
                  2 * 651   - 1 when "010",
                  2 * 1302  - 1 when "011",
                  2 * 2604  - 1 when "100",
                  2 * 5208  - 1 when "101",
                  2 * 10417 - 1 when "110",
                  2 * 20833 - 1 when others;

    process (GClock, GResetBar)
    begin
        if GResetBar = '0' then
            compte <= 0;
            huit   <= 0;
        elsif rising_edge(GClock) then
            if compte >= limite then
                compte <= 0;
                if huit = 7 then huit <= 0; else huit <= huit + 1; end if;
            else
                compte <= compte + 1;
            end if;
        end if;
    end process;

    t8      <= '1' when compte >= limite else '0';
    Tick8   <= t8;
    TickBit <= '1' when t8 = '1' and huit = 7 else '0';

end comportemental;
