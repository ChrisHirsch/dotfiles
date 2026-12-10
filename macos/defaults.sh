#!/bin/bash
# System and app preferences. Safe to re-run.
# Scroll direction and the appearance setting take effect after logging out.

echo "Repeating held keys instead of showing the accent menu (for vi mode)..."
defaults write -g ApplePressAndHoldEnabled -bool false

echo "Setting the key repeat rate..."
# Units of 15ms: 2 is 30ms between repeats, 15 is a 225ms delay before the
# first one. Both are faster than the System Settings sliders reach.
defaults write -g KeyRepeat -int 2
defaults write -g InitialKeyRepeat -int 15

echo "Scrolling in the direction the content moves, not the fingers..."
defaults write -g com.apple.swipescrolldirection -bool false

echo "Using dark mode..."
defaults write -g AppleInterfaceStyle -string Dark

echo "Turning off the substitutions that rewrite code and quotes..."
defaults write -g NSAutomaticCapitalizationEnabled -bool false
defaults write -g NSAutomaticSpellingCorrectionEnabled -bool false
defaults write -g NSAutomaticDashSubstitutionEnabled -bool false
defaults write -g NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write -g NSAutomaticPeriodSubstitutionEnabled -bool false

echo "Configuring Finder..."
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write -g AppleShowAllExtensions -bool true
# Nlsv is list view; the others are icflv (gallery), clmv (column), icnv (icon)
defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true
defaults write com.apple.finder ShowHardDrivesOnDesktop -bool true

echo "Saving screenshots and recordings to ~/Downloads..."
defaults write com.apple.screencapture location -string "$HOME/Downloads"
defaults write com.apple.screencapture location-screenshot -string "$HOME/Downloads"
defaults write com.apple.screencapture location-screenrecording -string "$HOME/Downloads"
# Ring the pointer where each click lands, for screen recordings
defaults write com.apple.screencapture showsClicks -bool true

echo "Showing a 24 hour clock with the date in the menu bar..."
defaults write com.apple.menuextra.clock Show24Hour -bool true
defaults write com.apple.menuextra.clock ShowDate -int 2

echo "Setting f.lux's wake time to 8:00..."
# Minutes after midnight. f.lux asks for your location on first launch; it isn't
# stored here because this repo is public.
defaults write org.herf.Flux wakeTime -int 480

killall Finder
killall SystemUIServer
# The clock lives in Control Center on recent macOS and in SystemUIServer
# before that, so only one of these is running
killall ControlCenter 2> /dev/null
