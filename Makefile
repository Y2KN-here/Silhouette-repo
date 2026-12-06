# Silhouette — Standalone iOS 9.3.5 / ARMv7 Application Makefile (Theos)
# Note: Use ARCHS=armv7 and SDK 9.3 (or 10.3) with deployment target 9.0.
# Built completely headlessly without ibtool or actool.

SDK_VERSION ?= 9.3
TARGET := iphone:clang:$(SDK_VERSION):9.0
ARCHS := armv7

# Keep packaging cleanly targeting /Applications/Silhouette.app (no Substrate tweak injection)
INSTALL_TARGET_PROCESSES =

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Silhouette
Silhouette_INSTALL_PATH = /Applications
Silhouette_FILES = \
	src/App/main.m \
	src/App/SILAppDelegate.m \
	src/App/SILTheme.m \
	src/App/SILIcons.m \
	src/App/SILAmbientColor.m \
	src/App/SILRootViewController.m \
	src/App/SILSpikeViewController.m \
	src/Library/SILModels.m \
	src/Library/SILLibraryService.m \
	src/Database/SILDatabase.m \
	src/Metadata/SILFLACMetadataReader.m \
	src/Artwork/SILArtworkManager.m \
	src/Importer/SILFileImporter.m \
	src/Importer/SILWiFiUploadServer.m \
	src/AudioEngine/SILRingBuffer.c \
	src/Decoder/SILFLACDecoder.m \
	src/Decoder/SILExtAudioDecoder.m \
	src/AudioEngine/SILAudioEngine.m \
	src/UI/Common/SILSilverChromeView.m \
	src/UI/Common/SILMiniPlayerBar.m \
	src/UI/Library/SILAlbumsViewController.m \
	src/UI/Library/SILAlbumDetailViewController.m \
	src/UI/Library/SILArtistsViewController.m \
	src/UI/Library/SILRecentViewController.m \
	src/UI/CoverFlow/SILCoverFlowViewController.m \
	src/UI/Playlists/SILPlaylistsViewController.m \
	src/UI/Playlists/SILPlaylistDetailViewController.m \
	src/UI/NowPlaying/SILNowPlayingViewController.m \
	src/UI/Queue/SILQueueViewController.m \
	src/UI/Equalizer/SILEqualizerViewController.m \
	src/UI/Import/SILImportViewController.m

Silhouette_FRAMEWORKS = \
	UIKit \
	Foundation \
	CoreGraphics \
	QuartzCore \
	AudioToolbox \
	CoreAudio \
	CoreMedia \
	AVFoundation \
	MediaPlayer \
	ImageIO

Silhouette_LIBRARIES = sqlite3
Silhouette_CFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Isrc
Silhouette_LDFLAGS = -Wl,-dead_strip
Silhouette_CODESIGN_FLAGS = -Sentitlements.plist

# Link static libFLAC.a when built via scripts/build_libflac_armv7.sh
LIBFLAC_DIR = third_party/prebuilt/armv7
ifneq ($(wildcard $(LIBFLAC_DIR)/lib/libFLAC.a),)
	Silhouette_CFLAGS += -DSIL_HAS_LIBFLAC=1 -I$(LIBFLAC_DIR)/include
	Silhouette_LDFLAGS += $(LIBFLAC_DIR)/lib/libFLAC.a
endif

include $(THEOS_MAKE_PATH)/application.mk

# Stage resources/Info.plist and flat PNG icons directly into Silhouette.app
before-stage::
	@mkdir -p $(THEOS_STAGING_DIR)/Applications/Silhouette.app
	@cp resources/Info.plist $(THEOS_STAGING_DIR)/Applications/Silhouette.app/Info.plist
	@cp resources/icons/*.png $(THEOS_STAGING_DIR)/Applications/Silhouette.app/ 2>/dev/null || true
	@chmod 0755 layout/DEBIAN/postinst layout/DEBIAN/postrm
