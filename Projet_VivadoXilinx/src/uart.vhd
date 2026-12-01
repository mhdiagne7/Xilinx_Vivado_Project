-- UART complet (figure 3 de l'enonce), structurel :
-- decodeur d'adresse + registres et IRQ + generateur de baud + emetteur +
-- recepteur (avec synchroniseur sur RxD).
-- Interface avec le « microcontroleur » (FSM UART) : UARTSelect, ADDR, RW,
-- DonneesEntree (ecriture), DonneesSortie (lecture) et IRQ.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity uart is
    port (
        GClock        : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar     : in  STD_LOGIC;                     -- reset global, actif a 0
        UARTSelect    : in  STD_LOGIC;
        ADDR          : in  STD_LOGIC_VECTOR(1 downto 0);
        RW            : in  STD_LOGIC;                     -- 1 = lecture, 0 = ecriture
        DonneesEntree : in  STD_LOGIC_VECTOR(7 downto 0);
        DonneesSortie : out STD_LOGIC_VECTOR(7 downto 0);
        IRQ           : out STD_LOGIC;
        RxD           : in  STD_LOGIC;                     -- du PC
        TxD           : out STD_LOGIC                      -- vers le PC
    );
end uart;

architecture structurel of uart is

    component decodeur_adresse
        port (
            UARTSelect : in STD_LOGIC;
            ADDR : in STD_LOGIC_VECTOR(1 downto 0);
            RW : in STD_LOGIC;
            LireRDR, EcrireTDR, LireSCSR, LireSCCR, EcrireSCCR : out STD_LOGIC
        );
    end component;
    component registres_uart
        port (
            GClock, GResetBar : in STD_LOGIC;
            DonneesEntree : in STD_LOGIC_VECTOR(7 downto 0);
            LireRDR, EcrireTDR, LireSCSR, LireSCCR, EcrireSCCR : in STD_LOGIC;
            ChargerTSR, ChargerRDR, ArretFaux : in STD_LOGIC;
            RSR : in STD_LOGIC_VECTOR(7 downto 0);
            DonneesSortie, TDR : out STD_LOGIC_VECTOR(7 downto 0);
            TDRE : out STD_LOGIC;
            SEL : out STD_LOGIC_VECTOR(2 downto 0);
            IRQ : out STD_LOGIC
        );
    end component;
    component generateur_baud
        port (
            GClock, GResetBar : in STD_LOGIC;
            SEL : in STD_LOGIC_VECTOR(2 downto 0);
            Tick8, TickBit : out STD_LOGIC
        );
    end component;
    component emetteur
        port (
            GClock, GResetBar, TickBit : in STD_LOGIC;
            TDR : in STD_LOGIC_VECTOR(7 downto 0);
            TDRE : in STD_LOGIC;
            Charger, TxD : out STD_LOGIC;
            EtatTx : out STD_LOGIC_VECTOR(2 downto 0)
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

    signal LireRDR, EcrireTDR, LireSCSR, LireSCCR, EcrireSCCR : STD_LOGIC;
    signal ChargerTSR, ChargerRDR, ArretFaux, TDRE : STD_LOGIC;
    signal Tick8, TickBit, RxDs : STD_LOGIC;
    signal TDR, RSR : STD_LOGIC_VECTOR(7 downto 0);
    signal SEL : STD_LOGIC_VECTOR(2 downto 0);
    signal EtatTx, EtatRx : STD_LOGIC_VECTOR(2 downto 0);

begin

    DEC  : decodeur_adresse port map (UARTSelect => UARTSelect, ADDR => ADDR, RW => RW,
                                      LireRDR => LireRDR, EcrireTDR => EcrireTDR,
                                      LireSCSR => LireSCSR, LireSCCR => LireSCCR,
                                      EcrireSCCR => EcrireSCCR);
    REGS : registres_uart port map (GClock => GClock, GResetBar => GResetBar,
                                    DonneesEntree => DonneesEntree,
                                    LireRDR => LireRDR, EcrireTDR => EcrireTDR, LireSCSR => LireSCSR,
                                    LireSCCR => LireSCCR, EcrireSCCR => EcrireSCCR,
                                    ChargerTSR => ChargerTSR, ChargerRDR => ChargerRDR,
                                    ArretFaux => ArretFaux, RSR => RSR,
                                    DonneesSortie => DonneesSortie, TDR => TDR, TDRE => TDRE,
                                    SEL => SEL, IRQ => IRQ);
    BAUD : generateur_baud port map (GClock => GClock, GResetBar => GResetBar, SEL => SEL,
                                     Tick8 => Tick8, TickBit => TickBit);
    TX   : emetteur port map (GClock => GClock, GResetBar => GResetBar, TickBit => TickBit,
                              TDR => TDR, TDRE => TDRE, Charger => ChargerTSR, TxD => TxD,
                              EtatTx => EtatTx);
    SYNC : synchroniseur port map (GClock => GClock, GResetBar => GResetBar, Entree => RxD,
                                   Sortie => RxDs);
    RX   : recepteur port map (GClock => GClock, GResetBar => GResetBar, Tick8 => Tick8,
                               RxD => RxDs, RSR => RSR, ChargerRDR => ChargerRDR,
                               ArretFaux => ArretFaux, EtatRx => EtatRx);

end structurel;
