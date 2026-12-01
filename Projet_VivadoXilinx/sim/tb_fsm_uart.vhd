-- Banc d'essai auto-verifiant de la FSM UART reliee a l'UART complet.
-- Le banc d'essai fournit l'etat des feux et joue le role du PC : il decode
-- les trames sur TxD (lecture au milieu de chaque bit) et envoie des
-- caracteres sur RxD. Verifie :
--  1) apres le reset : message « Mg_Sr » + retour chariot (etat A) ;
--  2) A -> B -> C -> D : « My_Sr », « Mr_Sg », « Mr_Sy » ;
--  3) le PC envoie 'x' : mode inverse ; D -> A donne « rS_gM » ;
--  4) deux changements d'etat rapproches pendant un envoi : le message en
--     cours se termine, puis le message du nouvel etat est envoye.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_fsm_uart is
end tb_fsm_uart;

architecture test of tb_fsm_uart is

    component fsm_uart
        port (
            GClock, GResetBar : in STD_LOGIC;
            EtatFeux : in STD_LOGIC_VECTOR(1 downto 0);
            IRQ : in STD_LOGIC;
            DonneesSortie : in STD_LOGIC_VECTOR(7 downto 0);
            UARTSelect : out STD_LOGIC;
            ADDR : out STD_LOGIC_VECTOR(1 downto 0);
            RW : out STD_LOGIC;
            DonneesEntree : out STD_LOGIC_VECTOR(7 downto 0);
            Inverse : out STD_LOGIC;
            EtatFsm : out STD_LOGIC_VECTOR(6 downto 0)
        );
    end component;
    component uart
        port (
            GClock, GResetBar, UARTSelect : in STD_LOGIC;
            ADDR : in STD_LOGIC_VECTOR(1 downto 0);
            RW : in STD_LOGIC;
            DonneesEntree : in STD_LOGIC_VECTOR(7 downto 0);
            DonneesSortie : out STD_LOGIC_VECTOR(7 downto 0);
            IRQ : out STD_LOGIC;
            RxD : in STD_LOGIC;
            TxD : out STD_LOGIC
        );
    end component;

    constant PERIODE : time := 10 ns;
    constant BIT_FPGA : time := 2608 * PERIODE;   -- 8 x 326 cycles
    constant BIT_PC   : time := 26042 ns;

    signal GClock    : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal EtatFeux  : STD_LOGIC_VECTOR(1 downto 0) := "00";
    signal IRQ, UARTSelect, RW, Inverse, TxD : STD_LOGIC;
    signal RxD       : STD_LOGIC := '1';
    signal ADDR      : STD_LOGIC_VECTOR(1 downto 0);
    signal DonneesEntree, DonneesSortie : STD_LOGIC_VECTOR(7 downto 0);
    signal EtatFsm   : STD_LOGIC_VECTOR(6 downto 0);
    signal Recu      : STD_LOGIC_VECTOR(7 downto 0) := x"00";   -- dernier octet decode
    signal nb_recus  : integer := 0;
    signal erreurs   : integer := 0;
    signal fin_sim   : boolean := false;

    type message is array (0 to 5) of STD_LOGIC_VECTOR(7 downto 0);
    constant MSG_A  : message := (x"4D", x"67", x"5F", x"53", x"72", x"0D");   -- Mg_Sr
    constant MSG_B  : message := (x"4D", x"79", x"5F", x"53", x"72", x"0D");   -- My_Sr
    constant MSG_C  : message := (x"4D", x"72", x"5F", x"53", x"67", x"0D");   -- Mr_Sg
    constant MSG_D  : message := (x"4D", x"72", x"5F", x"53", x"79", x"0D");   -- Mr_Sy
    constant MSG_AI : message := (x"72", x"53", x"5F", x"67", x"4D", x"0D");   -- rS_gM

begin

    FSM  : fsm_uart port map (GClock => GClock, GResetBar => GResetBar, EtatFeux => EtatFeux,
                              IRQ => IRQ, DonneesSortie => DonneesSortie, UARTSelect => UARTSelect,
                              ADDR => ADDR, RW => RW, DonneesEntree => DonneesEntree,
                              Inverse => Inverse, EtatFsm => EtatFsm);
    UUT  : uart port map (GClock => GClock, GResetBar => GResetBar, UARTSelect => UARTSelect,
                          ADDR => ADDR, RW => RW, DonneesEntree => DonneesEntree,
                          DonneesSortie => DonneesSortie, IRQ => IRQ, RxD => RxD, TxD => TxD);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    -- Le PC decode TxD : chaque octet recu incremente nb_recus
    PC_RX : process
        variable oct : STD_LOGIC_VECTOR(7 downto 0);
    begin
        wait until falling_edge(TxD);
        wait for BIT_FPGA / 2;
        for i in 0 to 7 loop
            wait for BIT_FPGA;
            oct(i) := TxD;
        end loop;
        wait for BIT_FPGA;
        if TxD /= '1' then
            report "ERREUR : bit d'arret recu par le PC" severity error;
        end if;
        Recu <= oct;
        nb_recus <= nb_recus + 1;
    end process;

    STIM : process
        variable debut, n0 : integer;

        -- Verifie les 6 caracteres d'un message ; depart = nombre d'octets deja
        -- recus avant ce message (-1 : on part du compte actuel)
        procedure attendre_message(m : message; nom : string; depart : integer := -1) is
        begin
            if depart < 0 then debut := nb_recus; else debut := depart; end if;
            for k in 0 to 5 loop
                if nb_recus < debut + k + 1 then
                    wait until nb_recus = debut + k + 1 for 2 ms;
                end if;
                if nb_recus /= debut + k + 1 or Recu /= m(k) then
                    report "ERREUR : message " & nom & ", caractere " & integer'image(k)
                        severity error;
                    erreurs <= erreurs + 1;
                    return;
                end if;
            end loop;
        end procedure;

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
        GResetBar <= '1';

        attendre_message(MSG_A, "Mg_Sr (apres le reset)");
        wait for 200 us;
        EtatFeux <= "01"; attendre_message(MSG_B, "My_Sr");
        wait for 200 us;
        EtatFeux <= "11"; attendre_message(MSG_C, "Mr_Sg");
        wait for 200 us;
        EtatFeux <= "10"; attendre_message(MSG_D, "Mr_Sy");
        wait for 200 us;

        pc_envoie(x"78");                         -- 'x' : mode inverse
        wait for 50 us;
        if Inverse /= '1' then
            report "ERREUR : le caractere recu n'a pas active le mode inverse" severity error;
            erreurs <= erreurs + 1;
        end if;
        EtatFeux <= "00"; attendre_message(MSG_AI, "rS_gM (inverse)");
        wait for 200 us;
        pc_envoie(x"78");                         -- retour au mode normal
        wait for 50 us;

        -- Deux changements rapproches : C arrive pendant l'envoi de « My_Sr »
        n0 := nb_recus;
        EtatFeux <= "01";
        wait for 300 us;                          -- envoi de « My_Sr » en cours
        EtatFeux <= "11";
        attendre_message(MSG_B, "My_Sr (envoi termine malgre le changement)", n0);
        attendre_message(MSG_C, "Mr_Sg (nouvel etat apres l'envoi)", n0 + 6);

        wait for 200 us;
        report "tb_fsm_uart termine : " & integer'image(erreurs) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
