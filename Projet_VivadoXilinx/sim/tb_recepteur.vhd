-- Banc d'essai auto-verifiant du recepteur (avec le generateur de baud et le
-- synchroniseur, SEL = 000 : 38 400 bauds).
-- Le banc d'essai joue le role du PC et envoie des trames sur RxD :
--  1) 'a' (61), 'Z' (5A), 00 et FF au debit exact (26,04 us par bit) ;
--  2) 'U' (55) avec un debit 2 % trop lent puis 2 % trop rapide (horloges
--     non synchronisees) : l'echantillonnage au milieu du bit les lit bien ;
--  3) un parasite a 0 de 5 us (faux depart) : aucun octet recu ;
--  4) une trame dont le bit d'arret vaut 0 : ArretFaux = 1 (erreur de trame).
-- Chaque octet est compare a la valeur de RSR au moment de ChargerRDR.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_recepteur is
end tb_recepteur;

architecture test of tb_recepteur is

    component generateur_baud
        port (
            GClock, GResetBar : in STD_LOGIC;
            SEL : in STD_LOGIC_VECTOR(2 downto 0);
            Tick8, TickBit : out STD_LOGIC
        );
    end component;
    component synchroniseur
        port (GClock, GResetBar, Entree : in STD_LOGIC; Sortie : out STD_LOGIC);
    end component;
    component recepteur
        port (
            GClock, GResetBar, Tick8, RxD : in STD_LOGIC;
            RSR : out STD_LOGIC_VECTOR(7 downto 0);
            ChargerRDR, ArretFaux : out STD_LOGIC;
            EtatRx : out STD_LOGIC_VECTOR(2 downto 0)
        );
    end component;

    constant PERIODE : time := 10 ns;
    constant BIT_PC  : time := 26042 ns;    -- 1 / 38400 s (debit exact du PC)

    signal GClock    : STD_LOGIC := '0';
    signal GResetBar : STD_LOGIC := '0';
    signal RxD       : STD_LOGIC := '1';    -- ligne venant du PC
    signal RxDs      : STD_LOGIC;           -- ligne synchronisee
    signal Tick8, TickBit, ChargerRDR, ArretFaux : STD_LOGIC;
    signal RSR       : STD_LOGIC_VECTOR(7 downto 0);
    signal EtatRx    : STD_LOGIC_VECTOR(2 downto 0);
    signal Dernier   : STD_LOGIC_VECTOR(7 downto 0) := x"00";
    signal FauxArret : STD_LOGIC := '0';
    signal nb_octets : integer := 0;
    signal erreurs   : integer := 0;
    signal fin_sim   : boolean := false;

begin

    BAUD : generateur_baud port map (GClock => GClock, GResetBar => GResetBar, SEL => "000",
                                     Tick8 => Tick8, TickBit => TickBit);
    SYNC : synchroniseur port map (GClock => GClock, GResetBar => GResetBar, Entree => RxD,
                                   Sortie => RxDs);
    RX   : recepteur port map (GClock => GClock, GResetBar => GResetBar, Tick8 => Tick8,
                               RxD => RxDs, RSR => RSR, ChargerRDR => ChargerRDR,
                               ArretFaux => ArretFaux, EtatRx => EtatRx);

    GClock <= not GClock after PERIODE / 2 when not fin_sim else '0';

    -- Memorise chaque octet recu
    process (GClock)
    begin
        if rising_edge(GClock) and ChargerRDR = '1' then
            Dernier   <= RSR;
            FauxArret <= ArretFaux;
            nb_octets <= nb_octets + 1;
        end if;
    end process;

    process
        -- Le PC envoie une trame : depart, 8 bits LSB en premier, arret
        procedure envoie(octet : STD_LOGIC_VECTOR(7 downto 0); duree : time;
                         arret : STD_LOGIC := '1') is
        begin
            RxD <= '0'; wait for duree;
            for i in 0 to 7 loop
                RxD <= octet(i); wait for duree;
            end loop;
            RxD <= arret; wait for duree;
            RxD <= '1'; wait for 2 * duree;
        end procedure;

        procedure verifie(attendu : STD_LOGIC_VECTOR(7 downto 0); n : integer;
                          fe : STD_LOGIC; msg : string) is
        begin
            if Dernier /= attendu or nb_octets /= n or FauxArret /= fe then
                report "ERREUR : " & msg severity error;
                erreurs <= erreurs + 1;
            end if;
        end procedure;
    begin
        wait for 25 ns;
        GResetBar <= '1';
        wait for 50 us;

        envoie(x"61", BIT_PC);             verifie(x"61", 1, '0', "a (61)");
        envoie(x"5A", BIT_PC);             verifie(x"5A", 2, '0', "Z (5A)");
        envoie(x"00", BIT_PC);             verifie(x"00", 3, '0', "00");
        envoie(x"FF", BIT_PC);             verifie(x"FF", 4, '0', "FF");
        envoie(x"55", BIT_PC * 102 / 100); verifie(x"55", 5, '0', "U a 2 % trop lent");
        envoie(x"55", BIT_PC * 98 / 100);  verifie(x"55", 6, '0', "U a 2 % trop rapide");

        RxD <= '0'; wait for 5 us; RxD <= '1';          -- faux depart
        wait for 300 us;
        verifie(x"55", 6, '0', "le faux depart a donne un octet");

        envoie(x"3C", BIT_PC, '0');        verifie(x"3C", 7, '1', "erreur de trame non detectee");
        envoie(x"42", BIT_PC);             verifie(x"42", 8, '0', "reprise apres l'erreur de trame");

        report "tb_recepteur termine : " & integer'image(erreurs) & " erreur(s)";
        fin_sim <= true;
        wait;
    end process;

end test;
