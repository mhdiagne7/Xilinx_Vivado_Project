-- Banc d'essai auto-verifiant de l'UART complet (registres, decodeur
-- d'adresse, IRQ, generateur de baud, emetteur et recepteur).
-- Le banc d'essai joue le role du microcontroleur avec deux procedures de
-- bus (ecriture et lecture d'un registre). TxD est reboucle sur RxD.
--  1) apres le reset : SCSR = 80 (TDRE = 1), IRQ = 0 ;
--  2) ecriture de SCCR = C0 (TIE = RIE = 1, 38 400 bauds) et relecture ; IRQ = 1 ;
--  3) envoi de 'U' puis 'M' (le 2e est ecrit pendant l'envoi du 1er) : les
--     deux octets reviennent par le bouclage ; RDRF et l'IRQ de reception
--     montent, la lecture de RDR remet RDRF a 0 ;
--  4) erreur de depassement : deux octets recus sans lire RDR -> OE = 1 ;
--  5) decodeur : une ecriture a l'adresse 01 ne change rien, et sans
--     UARTSelect le bus de sortie vaut 00 ;
--  6) erreur de trame : une trame venant du « PC » avec un arret a 0 -> FE = 1.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_uart is
end tb_uart;

architecture test of tb_uart is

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
    constant BIT_PC  : time := 26042 ns;
    constant A_DONNEES : STD_LOGIC_VECTOR(1 downto 0) := "00";
    constant A_SCSR    : STD_LOGIC_VECTOR(1 downto 0) := "01";
    constant A_SCCR    : STD_LOGIC_VECTOR(1 downto 0) := "10";
    constant CAR_K     : STD_LOGIC_VECTOR(7 downto 0) := x"4B";   -- 'K'

    signal GClock    : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal UARTSelect, RW : STD_LOGIC := '0';
    signal ADDR      : STD_LOGIC_VECTOR(1 downto 0) := "00";
    signal DonneesEntree, DonneesSortie : STD_LOGIC_VECTOR(7 downto 0);
    signal IRQ, TxD, RxD : STD_LOGIC;
    signal Bouclage  : boolean := true;
    signal RxD_PC    : STD_LOGIC := '1';
    signal Lu        : STD_LOGIC_VECTOR(7 downto 0);   -- derniere valeur lue
    signal erreurs   : integer := 0;
    signal fin_sim   : boolean := false;

begin

    UUT : uart port map (GClock => GClock, GResetBar => GResetBar, UARTSelect => UARTSelect,
                         ADDR => ADDR, RW => RW, DonneesEntree => DonneesEntree,
                         DonneesSortie => DonneesSortie, IRQ => IRQ, RxD => RxD, TxD => TxD);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';
    RxD    <= TxD when Bouclage else RxD_PC;

    process
        -- Cycle d'ecriture : un cycle d'horloge avec UARTSelect = 1, RW = 0
        procedure ecrire(a : STD_LOGIC_VECTOR(1 downto 0); d : STD_LOGIC_VECTOR(7 downto 0)) is
        begin
            wait until falling_edge(GClock);
            UARTSelect <= '1'; ADDR <= a; RW <= '0'; DonneesEntree <= d;
            wait until falling_edge(GClock);
            UARTSelect <= '0'; DonneesEntree <= x"00";
        end procedure;
        -- Cycle de lecture : la valeur est prise sur le front montant
        procedure lire(a : STD_LOGIC_VECTOR(1 downto 0)) is
        begin
            wait until falling_edge(GClock);
            UARTSelect <= '1'; ADDR <= a; RW <= '1';
            wait until rising_edge(GClock);
            Lu <= DonneesSortie;
            wait until falling_edge(GClock);
            UARTSelect <= '0'; RW <= '0';
        end procedure;
        procedure verifie(cond : boolean; msg : string) is
        begin
            if not cond then
                report "ERREUR : " & msg severity error;
                erreurs <= erreurs + 1;
            end if;
        end procedure;
        procedure attendre_rdrf is
        begin
            loop
                lire(A_SCSR);
                exit when Lu(6) = '1';
                wait for 5 us;
            end loop;
        end procedure;
    begin
        DonneesEntree <= x"00";
        wait for 25 ns;
        GResetBar <= '1';
        wait for 100 ns;

        -- 1) Etat apres le reset
        lire(A_SCSR);
        verifie(Lu = x"80", "SCSR apres le reset (80 attendu)");
        verifie(IRQ = '0', "IRQ apres le reset");

        -- 2) SCCR : TIE = RIE = 1, SEL = 000
        ecrire(A_SCCR, x"C0");
        lire(A_SCCR);
        verifie(Lu = x"C0", "relecture de SCCR");
        wait for 1 ns;
        verifie(IRQ = '1', "IRQ = TIE.TDRE attendue");

        -- 3) Envoi de 'U' puis 'M' avec bouclage
        ecrire(A_DONNEES, x"55");
        wait for 1 ns;
        verifie(IRQ = '0', "IRQ apres l'ecriture de TDR (TDRE = 0)");
        wait until IRQ = '1';                     -- TDR copie dans TSR : TDRE = 1
        lire(A_SCSR);
        verifie(Lu(7) = '1' and Lu(6) = '0', "TDRE = 1 et RDRF = 0 pendant l'envoi");
        ecrire(A_DONNEES, x"4D");                 -- 2e octet pendant l'envoi du 1er
        ecrire(A_SCCR, x"40");                    -- TIE = 0 : IRQ seulement en reception
        wait until IRQ = '1';                     -- RIE.RDRF : 'U' recu
        lire(A_SCSR);
        verifie(Lu(6) = '1', "RDRF = 1 apres la reception");
        lire(A_DONNEES);
        verifie(Lu = x"55", "RDR = 55 attendu");
        wait for 1 ns;
        verifie(IRQ = '0', "la lecture de RDR doit remettre RDRF a 0");
        attendre_rdrf;
        lire(A_DONNEES);
        verifie(Lu = x"4D", "RDR = 4D attendu");

        -- 4) Erreur de depassement : 2 octets sans lire RDR
        ecrire(A_DONNEES, x"31");
        wait until IRQ = '1';
        ecrire(A_DONNEES, x"32");
        wait for 600 us;
        lire(A_SCSR);
        verifie(Lu(1) = '1', "OE = 1 attendu");
        lire(A_DONNEES);
        verifie(Lu = x"32", "RDR = dernier octet recu (32)");
        lire(A_SCSR);
        verifie(Lu(1) = '0' and Lu(6) = '0', "OE et RDRF remis a 0 par la lecture");

        -- 5) Decodeur d'adresse
        ecrire(A_SCSR, x"FF");                    -- adresse 01 en ecriture : aucune action
        lire(A_SCCR);
        verifie(Lu = x"40", "l'ecriture a l'adresse 01 a modifie SCCR");
        lire(A_SCSR);
        verifie(Lu = x"80", "l'ecriture a l'adresse 01 a modifie SCSR");
        wait until falling_edge(GClock);
        ADDR <= A_SCCR; RW <= '1';                -- lecture sans UARTSelect
        wait until rising_edge(GClock);
        verifie(DonneesSortie = x"00", "bus de sortie different de 00 sans UARTSelect");
        RW <= '0';

        -- 6) Erreur de trame : le « PC » envoie 'K' avec un arret a 0
        Bouclage <= false;
        wait for 50 us;
        RxD_PC <= '0'; wait for BIT_PC;
        for i in 0 to 7 loop
            RxD_PC <= CAR_K(i); wait for BIT_PC;
        end loop;
        RxD_PC <= '0'; wait for BIT_PC;
        RxD_PC <= '1'; wait for 3 * BIT_PC;
        lire(A_SCSR);
        verifie(Lu(0) = '1' and Lu(6) = '1', "FE = 1 et RDRF = 1 attendus");
        lire(A_DONNEES);
        verifie(Lu = x"4B", "RDR = 4B attendu");

        report "tb_uart termine : " & integer'image(erreurs) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
