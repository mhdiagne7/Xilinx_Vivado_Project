-- Registres de l'UART (section 5.1) et generateur d'interruption (5.5), structurel.
--   TDR  : 8 bascules, chargees par EcrireTDR
--   RDR  : 8 bascules, chargees par ChargerRDR (fin de trame du recepteur)
--   SCCR : 8 bascules, chargees par EcrireSCCR ; bit 7 = TIE, bit 6 = RIE,
--          bits 2..0 = SEL (bits 5..3 inutilises)
--   SCSR : bit 7 = TDRE, bit 6 = RDRF, bit 1 = OE, bit 0 = FE (autres a 0)
-- Bits d'etat (bascules) :
--   TDRE+ = ChargerTSR + TDRE.EcrireTDR'        (vaut 1 apres le reset)
--   RDRF+ = ChargerRDR + RDRF.LireRDR'
--   OE+   = ChargerRDR.RDRF + OE.LireRDR'       (octet recu avant lecture de RDR)
--   FE+   = ChargerRDR.ArretFaux + FE.ChargerRDR'.LireRDR'
-- Interruption : IRQ = TIE.TDRE + RIE.(RDRF + OE)
-- Bus de sortie : a l'interieur du FPGA, le bus de donnees bidirectionnel est
-- remplace par deux bus a sens unique ; DonneesSortie vaut le registre lu,
-- et 00 si aucun registre n'est lu (au lieu de l'etat Z).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity registres_uart is
    port (
        GClock        : in  STD_LOGIC;                     -- horloge globale 100 MHz
        GResetBar     : in  STD_LOGIC;                     -- reset global, actif a 0
        DonneesEntree : in  STD_LOGIC_VECTOR(7 downto 0);  -- bus : FSM -> UART
        LireRDR, EcrireTDR, LireSCSR, LireSCCR, EcrireSCCR : in STD_LOGIC;
        ChargerTSR    : in  STD_LOGIC;                     -- de l'emetteur
        ChargerRDR    : in  STD_LOGIC;                     -- du recepteur
        ArretFaux     : in  STD_LOGIC;                     -- du recepteur
        RSR           : in  STD_LOGIC_VECTOR(7 downto 0);  -- du recepteur
        DonneesSortie : out STD_LOGIC_VECTOR(7 downto 0);  -- bus : UART -> FSM
        TDR           : out STD_LOGIC_VECTOR(7 downto 0);  -- vers l'emetteur
        TDRE          : out STD_LOGIC;                     -- vers l'emetteur
        SEL           : out STD_LOGIC_VECTOR(2 downto 0);  -- vers le generateur de baud
        IRQ           : out STD_LOGIC
    );
end registres_uart;

architecture structurel of registres_uart is

    component enARdFF_2
        port (
            i_resetBar  : in  STD_LOGIC;
            i_d         : in  STD_LOGIC;
            i_enable    : in  STD_LOGIC;
            i_clock     : in  STD_LOGIC;
            o_q, o_qBar : out STD_LOGIC
        );
    end component;

    signal Rtdr, Rtdrb, Rrdr, Rrdrb, Rsccr, Rsccrb : STD_LOGIC_VECTOR(7 downto 0);
    signal SCSR : STD_LOGIC_VECTOR(7 downto 0);
    signal BitTdre, nBitTdre, nBitTdreB, nBitTdreN, Rdrf, RdrfB, RdrfN : STD_LOGIC;
    signal Oe, OeB, OeN, Fe, FeB, FeN : STD_LOGIC;
    signal TIE, RIE : STD_LOGIC;

begin

    -- Registres de donnees et de commande
    REGS : for i in 0 to 7 generate
        FF_TDR  : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DonneesEntree(i),
                                      i_enable => EcrireTDR, i_clock => GClock,
                                      o_q => Rtdr(i), o_qBar => Rtdrb(i));
        FF_RDR  : enARdFF_2 port map (i_resetBar => GResetBar, i_d => RSR(i),
                                      i_enable => ChargerRDR, i_clock => GClock,
                                      o_q => Rrdr(i), o_qBar => Rrdrb(i));
        FF_SCCR : enARdFF_2 port map (i_resetBar => GResetBar, i_d => DonneesEntree(i),
                                      i_enable => EcrireSCCR, i_clock => GClock,
                                      o_q => Rsccr(i), o_qBar => Rsccrb(i));
    end generate;

    -- Bits d'etat. La bascule de TDRE memorise TDRE' : apres le reset, TDRE = 1.
    nBitTdreN <= not (ChargerTSR or (BitTdre and not EcrireTDR));
    FF_TDRE : enARdFF_2 port map (i_resetBar => GResetBar, i_d => nBitTdreN, i_enable => '1',
                                  i_clock => GClock, o_q => nBitTdre, o_qBar => BitTdre);
    RdrfN <= ChargerRDR or (Rdrf and not LireRDR);
    FF_RDRF : enARdFF_2 port map (i_resetBar => GResetBar, i_d => RdrfN, i_enable => '1',
                                  i_clock => GClock, o_q => Rdrf, o_qBar => RdrfB);
    OeN <= (ChargerRDR and Rdrf) or (Oe and not LireRDR);
    FF_OE   : enARdFF_2 port map (i_resetBar => GResetBar, i_d => OeN, i_enable => '1',
                                  i_clock => GClock, o_q => Oe, o_qBar => OeB);
    FeN <= (ChargerRDR and ArretFaux) or (Fe and not ChargerRDR and not LireRDR);
    FF_FE   : enARdFF_2 port map (i_resetBar => GResetBar, i_d => FeN, i_enable => '1',
                                  i_clock => GClock, o_q => Fe, o_qBar => FeB);

    SCSR <= BitTdre & Rdrf & "0000" & Oe & Fe;
    TIE  <= Rsccr(7);
    RIE  <= Rsccr(6);

    -- Generateur d'interruption
    IRQ <= (TIE and BitTdre) or (RIE and (Rdrf or Oe));

    -- Multiplexeur du bus de sortie (portes ET-OU)
    BUS_SORTIE : for i in 0 to 7 generate
        DonneesSortie(i) <= (Rrdr(i) and LireRDR) or (SCSR(i) and LireSCSR)
                            or (Rsccr(i) and LireSCCR);
    end generate;

    TDR  <= Rtdr;
    TDRE <= BitTdre;
    SEL  <= Rsccr(2 downto 0);

end structurel;
