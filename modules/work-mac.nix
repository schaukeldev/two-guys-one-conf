# shared by the work macs (m3-pro, m4-pro)
{lib, ...}: let
  # installed and kept up to date by the company's device management, and licensed to the
  # machine, so mas can't install or upgrade them with a personal apple id
  companyApps = {
    MicrosoftExcel = 462058435;
    MicrosoftOneNote = 784801555;
    MicrosoftOutlook = 985367838;
    MicrosoftPowerPoint = 462062816;
    MicrosoftWord = 462054704;
    OneDrive = 823766827;
    UniversalPrint = 6450432292;
  };
in {
  # listed only so brew bundle's cleanup keeps them, the installer skips them by id
  homebrew.masApps = companyApps;
  homebrew.onActivation.extraEnv.HOMEBREW_BUNDLE_MAS_SKIP =
    lib.concatMapStringsSep " " toString (lib.attrValues companyApps);
}
