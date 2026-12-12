#include "paths.h"
#include <filesystem>
#include <fstream>
#include <iostream>

namespace fs = std::filesystem;

int main(int argc, char **argv)
{
    if (argc != 3) return 2;
    PATHS::Init(false);
    const fs::path resources(argv[1]), home(argv[2]);
    const auto support = home / "Library/Application Support/stuntrally3";
    if (!fs::equivalent(PATHS::GameConfigDir(), resources / "config") ||
        !fs::equivalent(PATHS::Data(), resources / "data") ||
        !fs::equivalent(PATHS::UserConfigDir(), support / "config") ||
        !fs::equivalent(PATHS::TracksUser(), support / "tracks") ||
        !fs::equivalent(PATHS::CacheDir(), home / "Library/Caches/stuntrally3") ||
        !std::ifstream(PATHS::GameConfigDir() + "/game-default.cfg") ||
        !std::ifstream(PATHS::CarSim() + "/normal/cars/HI.car"))
        return 1;
    std::ofstream record(fs::path(PATHS::Records()) / "probe.txt");
    record << "HI";
    record.close();
    return record.fail();
}
