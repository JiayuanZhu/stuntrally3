#include "System/StaticPluginLoader.h"
#include <OgreAbiUtils.h>
#include <OgreRoot.h>
#include <MyGUI_Ogre2Platform.h>
#include <iostream>

int main()
{
    const Ogre::AbiCookie cookie = Ogre::generateAbiCookie();
    StaticPluginLoader plugins;
    Ogre::Root root(&cookie, "", "", "engine-check.log");
    plugins.install(&root);
    auto *metal = root.getRenderSystemByName("Metal Rendering Subsystem");
    if (!metal) return 1;
    root.setRenderSystem(metal);
    MyGUI::Ogre2Platform gui;
    std::cout << metal->getName() << '\n';
    return 0;
}
