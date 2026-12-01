-- Controleur de feux de circulation deboguable : entite de niveau superieur,
-- structurelle (figure 9 de l'enonce, sans le Lab 4 qui ne fait pas partie
-- des entrees/sorties du tableau 4).
--   diviseurs d'horloge -> validations en_1hz, 100 Hz et rafraichissement
--   systeme_feux (Lab 3) -> feux, compteur, information d'etat
--   fsm_uart (microcontroleur simule) <-> uart (bus + IRQ) -> TxD / RxD
--   affichage -> compteur en decimal sur AN0 / AN4 (boni)
-- Toute la conception utilise l'horloge de 100 MHz (aucune PLL ni horloge
-- derivee) et le reset global CPU_RESETN (actif a 0).
-- Les generiques DIV_* permettent d'accelerer les validations en simulation.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity top_level is
    generic (
        DIV_1HZ   : natural := 99999999;    -- en_1hz
        DIV_100HZ : natural := 999999;      -- anti-rebond (100 Hz)
        DIV_AFF   : natural := 131071       -- alternance des chiffres (~763 Hz)
    );
    port (
        GClock : in  STD_LOGIC;                     -- CLK100MHZ (E3)
        GReset : in  STD_LOGIC;                     -- CPU_RESETN (C12), actif a 0
        SSCS   : in  STD_LOGIC;                     -- capteur de voiture (BTNC)
        SW1    : in  STD_LOGIC_VECTOR(3 downto 0);  -- SW[3:0] : vert de la rue principale
        SW2    : in  STD_LOGIC_VECTOR(3 downto 0);  -- SW[7:4] : vert de la rue secondaire
        RxD    : in  STD_LOGIC;                     -- UART_TXD_IN (C4)
        TxD    : out STD_LOGIC;                     -- UART_RXD_OUT (D4)
        MSTL   : out STD_LOGIC_VECTOR(2 downto 0);  -- LED16 : rouge, jaune (bleu), vert
        SSTL   : out STD_LOGIC_VECTOR(2 downto 0);  -- LED17 : rouge, jaune (bleu), vert
        SEG    : out STD_LOGIC_VECTOR(6 downto 0);  -- cathodes CA..CG
        DP     : out STD_LOGIC;                     -- point decimal (eteint)
        AN     : out STD_LOGIC_VECTOR(7 downto 0)   -- anodes AN0..AN7
    );
end top_level;

architecture structurel of top_level is

    component diviseur_horloge
        generic (DIV_MAX : natural);
        port (GClock, GResetBar : in STD_LOGIC; Tick : out STD_LOGIC);
    end component;
    component systeme_feux
        port (
            GClock, GResetBar, En1Hz, En100Hz, Capteur : in STD_LOGIC;
            MSC, SSC   : in  STD_LOGIC_VECTOR(3 downto 0);
            MSTL, SSTL : out STD_LOGIC_VECTOR(2 downto 0);
            Compteur   : out STD_LOGIC_VECTOR(3 downto 0);
            Etat       : out STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;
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
    component affichage
        port (
            GClock, GResetBar, Tick : in STD_LOGIC;
            Valeur : in STD_LOGIC_VECTOR(3 downto 0);
            BCD1, BCD2 : out STD_LOGIC_VECTOR(3 downto 0);
            SEG : out STD_LOGIC_VECTOR(6 downto 0);
            AN : out STD_LOGIC_VECTOR(7 downto 0)
        );
    end component;

    signal En1Hz, En100Hz, TickAff : STD_LOGIC;
    signal Etat     : STD_LOGIC_VECTOR(1 downto 0);
    signal Compteur : STD_LOGIC_VECTOR(3 downto 0);
    signal UARTSelect, RW, IRQ, Inverse : STD_LOGIC;
    signal ADDR     : STD_LOGIC_VECTOR(1 downto 0);
    signal DonneesEntree, DonneesSortie : STD_LOGIC_VECTOR(7 downto 0);
    signal EtatFsm  : STD_LOGIC_VECTOR(6 downto 0);
    signal BCD1, BCD2 : STD_LOGIC_VECTOR(3 downto 0);

begin

    DIV1  : diviseur_horloge generic map (DIV_MAX => DIV_1HZ)
                             port map (GClock => GClock, GResetBar => GReset, Tick => En1Hz);
    DIV2  : diviseur_horloge generic map (DIV_MAX => DIV_100HZ)
                             port map (GClock => GClock, GResetBar => GReset, Tick => En100Hz);
    DIV3  : diviseur_horloge generic map (DIV_MAX => DIV_AFF)
                             port map (GClock => GClock, GResetBar => GReset, Tick => TickAff);

    FEUX  : systeme_feux port map (GClock => GClock, GResetBar => GReset, En1Hz => En1Hz,
                                   En100Hz => En100Hz, Capteur => SSCS, MSC => SW1, SSC => SW2,
                                   MSTL => MSTL, SSTL => SSTL, Compteur => Compteur, Etat => Etat);

    MICRO : fsm_uart port map (GClock => GClock, GResetBar => GReset, EtatFeux => Etat, IRQ => IRQ,
                               DonneesSortie => DonneesSortie, UARTSelect => UARTSelect,
                               ADDR => ADDR, RW => RW, DonneesEntree => DonneesEntree,
                               Inverse => Inverse, EtatFsm => EtatFsm);
    COM   : uart port map (GClock => GClock, GResetBar => GReset, UARTSelect => UARTSelect,
                           ADDR => ADDR, RW => RW, DonneesEntree => DonneesEntree,
                           DonneesSortie => DonneesSortie, IRQ => IRQ, RxD => RxD, TxD => TxD);

    AFF   : affichage port map (GClock => GClock, GResetBar => GReset, Tick => TickAff,
                                Valeur => Compteur, BCD1 => BCD1, BCD2 => BCD2, SEG => SEG, AN => AN);

    DP <= '1';

end structurel;
