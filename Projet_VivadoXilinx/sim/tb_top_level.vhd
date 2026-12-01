-- Banc d'essai auto-verifiant du systeme complet (top_level).
-- Temps accelere : 1 s des feux = 1 ms (DIV_1HZ = 99 999), anti-rebond a
-- 100 kHz, MSC = 3 (SW1), SSC = 2 (SW2). Le banc d'essai joue le role du PC :
-- il decode les trames sur TxD et envoie des caracteres sur RxD.
-- A chaque message complet (retour chariot recu), il compare le message
-- a l'etat des feux affiche a ce moment-la (MSTL / SSTL).
-- Scenario :
--  1) reset : « Mg_Sr » ;
--  2) appui sur BTNC : « My_Sr », « Mr_Sg », « Mr_Sy », puis « Mg_Sr » ;
--  3) le PC envoie 'x' (mode inverse) puis nouvel appui : les messages
--     arrivent a l'envers (« rS_yM », « gS_rM », « yS_rM », « rS_gM »).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_top_level is
end tb_top_level;

architecture test of tb_top_level is

    component top_level
        generic (DIV_1HZ, DIV_100HZ, DIV_AFF : natural);
        port (
            GClock, GReset, SSCS : in STD_LOGIC;
            SW1, SW2 : in STD_LOGIC_VECTOR(3 downto 0);
            RxD : in STD_LOGIC;
            TxD : out STD_LOGIC;
            MSTL, SSTL : out STD_LOGIC_VECTOR(2 downto 0);
            SEG : out STD_LOGIC_VECTOR(6 downto 0);
            DP : out STD_LOGIC;
            AN : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    constant PERIODE  : time := 10 ns;
    constant BIT_FPGA : time := 2608 * PERIODE;
    constant BIT_PC   : time := 26042 ns;

    type message is array (0 to 5) of STD_LOGIC_VECTOR(7 downto 0);

    signal GClock : STD_LOGIC := '0';
    signal GReset : STD_LOGIC := '0';
    signal SSCS   : STD_LOGIC := '0';
    signal SW1    : STD_LOGIC_VECTOR(3 downto 0) := "0011";
    signal SW2    : STD_LOGIC_VECTOR(3 downto 0) := "0010";
    signal RxD    : STD_LOGIC := '1';
    signal TxD, DP : STD_LOGIC;
    signal MSTL, SSTL : STD_LOGIC_VECTOR(2 downto 0);
    signal SEG    : STD_LOGIC_VECTOR(6 downto 0);
    signal AN     : STD_LOGIC_VECTOR(7 downto 0);
    signal Inverse_att : boolean := false;     -- mode attendu par le banc d'essai
    signal Recu   : STD_LOGIC_VECTOR(7 downto 0) := x"00";
    signal nb_messages, err_msg : integer := 0;
    signal erreurs : integer := 0;
    signal fin_sim : boolean := false;

    -- Couleur ASCII d'un feu one-hot (rouge, jaune, vert)
    function couleur(f : STD_LOGIC_VECTOR(2 downto 0)) return STD_LOGIC_VECTOR is
    begin
        if f = "001" then return x"67";            -- g
        elsif f = "010" then return x"79";         -- y
        else return x"72"; end if;                 -- r
    end function;

begin

    UUT : top_level generic map (DIV_1HZ => 99999, DIV_100HZ => 999, DIV_AFF => 15)
        port map (GClock => GClock, GReset => GReset, SSCS => SSCS, SW1 => SW1, SW2 => SW2,
                  RxD => RxD, TxD => TxD, MSTL => MSTL, SSTL => SSTL, SEG => SEG, DP => DP, AN => AN);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    -- Le PC decode TxD et verifie chaque message complet
    PC_RX : process
        variable oct : STD_LOGIC_VECTOR(7 downto 0);
        variable buf, att : message;
        variable n : integer := 0;
    begin
        wait until falling_edge(TxD);
        wait for BIT_FPGA / 2;
        for i in 0 to 7 loop
            wait for BIT_FPGA;
            oct(i) := TxD;
        end loop;
        wait for BIT_FPGA;
        Recu <= oct;
        if n <= 5 then buf(n) := oct; end if;
        n := n + 1;
        if oct = x"0D" then
            if Inverse_att then
                att := (couleur(SSTL), x"53", x"5F", couleur(MSTL), x"4D", x"0D");
            else
                att := (x"4D", couleur(MSTL), x"5F", x"53", couleur(SSTL), x"0D");
            end if;
            if n /= 6 or buf /= att then
                report "ERREUR : message " & integer'image(nb_messages + 1)
                    & " different de l'etat des feux" severity error;
                err_msg <= err_msg + 1;
            end if;
            nb_messages <= nb_messages + 1;
            n := 0;
        end if;
    end process;

    STIM : process
        procedure pc_envoie(octet : STD_LOGIC_VECTOR(7 downto 0)) is
        begin
            RxD <= '0'; wait for BIT_PC;
            for i in 0 to 7 loop
                RxD <= octet(i); wait for BIT_PC;
            end loop;
            RxD <= '1'; wait for BIT_PC;
        end procedure;
    begin
        wait for 25 ns;
        GReset <= '1';

        -- 1) Message apres le reset
        wait until nb_messages = 1 for 5 ms;
        if nb_messages /= 1 or MSTL /= "001" then
            report "ERREUR : pas de « Mg_Sr » apres le reset" severity error;
            erreurs <= erreurs + 1;
        end if;

        -- 2) Voiture sur la rue secondaire : cycle complet, retour en A
        wait for 1 ms;
        SSCS <= '1'; wait for 100 us; SSCS <= '0';
        wait until nb_messages = 5 for 20 ms;
        if nb_messages /= 5 or MSTL /= "001" then
            report "ERREUR : cycle normal incomplet" severity error;
            erreurs <= erreurs + 1;
        end if;

        -- 3) Mode inverse, puis nouveau cycle
        wait for 1 ms;
        Inverse_att <= true;
        pc_envoie(x"78");                          -- 'x'
        wait for 500 us;
        SSCS <= '1'; wait for 100 us; SSCS <= '0';
        wait until nb_messages = 9 for 20 ms;
        if nb_messages /= 9 or MSTL /= "001" then
            report "ERREUR : cycle inverse incomplet" severity error;
            erreurs <= erreurs + 1;
        end if;

        wait for 500 us;
        report "tb_top_level termine : " & integer'image(nb_messages) & " messages, "
            & integer'image(erreurs + err_msg) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
