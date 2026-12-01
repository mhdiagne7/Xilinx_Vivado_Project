-- Systeme des feux de circulation (Lab 3) adapte au projet, structurel.
-- Memes blocs qu'au Lab 3 (FSM de Moore a 4 etats, compteurs de vert MS et
-- SS, minuterie des jaunes, anti-rebond et memoire du capteur), mais tous
-- cadences par l'horloge globale de 100 MHz :
--   * En1Hz   remplace l'horloge de 1 Hz (FSM, compteurs, minuterie) ;
--   * En100Hz remplace l'horloge de 100 Hz (anti-rebond, memoire).
-- Nouvelle sortie Etat (y1 y0) pour la FSM UART : A = 00 (MS vert),
-- B = 01 (MS jaune), C = 11 (SS vert), D = 10 (SS jaune).
-- Le Lab 3 avait un interrupteur LOAD_FSM : il n'existe plus dans le projet.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity systeme_feux is
    port (
        GClock    : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar : in  STD_LOGIC;                     -- reset global, actif a 0
        En1Hz     : in  STD_LOGIC;                     -- validation a 1 Hz
        En100Hz   : in  STD_LOGIC;                     -- validation a 100 Hz
        Capteur   : in  STD_LOGIC;                     -- bouton brut (BTNC)
        MSC       : in  STD_LOGIC_VECTOR(3 downto 0);  -- duree du vert MS (SW[3:0])
        SSC       : in  STD_LOGIC_VECTOR(3 downto 0);  -- duree du vert SS (SW[7:4])
        MSTL      : out STD_LOGIC_VECTOR(2 downto 0);  -- feu MS (rouge, jaune, vert)
        SSTL      : out STD_LOGIC_VECTOR(2 downto 0);  -- feu SS (rouge, jaune, vert)
        Compteur  : out STD_LOGIC_VECTOR(3 downto 0);  -- compteur du vert en cours
        Etat      : out STD_LOGIC_VECTOR(1 downto 0)   -- information d'etat
    );
end systeme_feux;

architecture structurel of systeme_feux is

    component debouncer_2
        port (i_resetBar, i_clock, i_enable, i_raw : in STD_LOGIC; o_clean : out STD_LOGIC);
    end component;
    component memoire_voiture
        port (GClock, En, GResetBar, Bouton, VertSS : in STD_LOGIC; Voiture : out STD_LOGIC);
    end component;
    component compteur_vert
        port (
            GClock, GResetBar, Load, Vert : in  STD_LOGIC;
            Max    : in  STD_LOGIC_VECTOR(3 downto 0);
            Fini   : out STD_LOGIC;
            Valeur : out STD_LOGIC_VECTOR(3 downto 0)
        );
    end component;
    component minuterie_jaunes
        port (
            GClock, GResetBar, Load, JauneMS, JauneSS : in STD_LOGIC;
            MTE, STE : out STD_LOGIC;
            Valeur   : out STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;
    component fsm_controleur
        port (
            GClock, GResetBar, Load    : in  STD_LOGIC;
            SSCS, MSCE, MTE, SSCE, STE : in  STD_LOGIC;
            MSTL, SSTL                 : out STD_LOGIC_VECTOR(2 downto 0);
            Etat                       : out STD_LOGIC_VECTOR(1 downto 0)
        );
    end component;

    signal Propre, SSCS         : STD_LOGIC;
    signal MSCE, SSCE, MTE, STE : STD_LOGIC;
    signal ms, ss               : STD_LOGIC_VECTOR(2 downto 0);
    signal ValMS, ValSS         : STD_LOGIC_VECTOR(3 downto 0);
    signal ValT                 : STD_LOGIC_VECTOR(1 downto 0);

begin

    DEB : debouncer_2 port map (i_resetBar => GResetBar, i_clock => GClock, i_enable => En100Hz,
                                i_raw => Capteur, o_clean => Propre);
    MEM : memoire_voiture port map (GClock => GClock, En => En100Hz, GResetBar => GResetBar,
                                    Bouton => Propre, VertSS => ss(0), Voiture => SSCS);
    CPT_MS : compteur_vert port map (GClock => GClock, GResetBar => GResetBar, Load => En1Hz,
                                     Vert => ms(0), Max => MSC, Fini => MSCE, Valeur => ValMS);
    CPT_SS : compteur_vert port map (GClock => GClock, GResetBar => GResetBar, Load => En1Hz,
                                     Vert => ss(0), Max => SSC, Fini => SSCE, Valeur => ValSS);
    MIN : minuterie_jaunes port map (GClock => GClock, GResetBar => GResetBar, Load => En1Hz,
                                     JauneMS => ms(1), JauneSS => ss(1),
                                     MTE => MTE, STE => STE, Valeur => ValT);
    FSM : fsm_controleur port map (GClock => GClock, GResetBar => GResetBar, Load => En1Hz,
                                   SSCS => SSCS, MSCE => MSCE, MTE => MTE, SSCE => SSCE, STE => STE,
                                   MSTL => ms, SSTL => ss, Etat => Etat);

    MSTL <= ms;
    SSTL <= ss;
    -- Un seul compteur de vert est actif a la fois : OU bit a bit
    Compteur <= ValMS or ValSS;

end structurel;
