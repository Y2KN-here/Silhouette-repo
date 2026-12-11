# Silhouette — Standalone iOS 6.1.3+ / ARMv7 Application Makefile (Theos)
# Note: Use ARCHS=armv7 and SDK 9.3 (or 10.3) with deployment target 6.0.
# Built completely headlessly without ibtool or actool.

SDK_VERSION ?= 9.3
TARGET := iphone:clang:$(SDK_VERSION):6.0
ARCHS := armv7

# Keep packaging cleanly targeting /Applications/SilhouetteClassic.app (no Substrate tweak injection)
INSTALL_TARGET_PROCESSES =

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = SilhouetteClassic
SilhouetteClassic_INSTALL_PATH = /Applications
SilhouetteClassic_FILES = \
	src/App/main.m \
	src/App/SILAppDelegate.m \
	src/App/SILTheme.m \
	src/App/SILCompat.m \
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

SilhouetteClassic_FRAMEWORKS = \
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

SilhouetteClassic_LIBRARIES = sqlite3
SilhouetteClassic_CFLAGS = -fobjc-arc -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-declarations -Isrc
SilhouetteClassic_LDFLAGS = -Wl,-dead_strip
SilhouetteClassic_CODESIGN_FLAGS = -Sentitlements.plist

# Link static libFLAC.a when built via scripts/build_libflac_armv7.sh
LIBFLAC_DIR = third_party/prebuilt/armv7
ifneq ($(wildcard $(LIBFLAC_DIR)/lib/libFLAC.a),)
	SilhouetteClassic_CFLAGS += -DSIL_HAS_LIBFLAC=1 -I$(LIBFLAC_DIR)/include
	SilhouetteClassic_LDFLAGS += $(LIBFLAC_DIR)/lib/libFLAC.a
endif

include $(THEOS_MAKE_PATH)/application.mk

# Stage resources/Info.plist and flat PNG icons directly into SilhouetteClassic.app
before-stage::
	@mkdir -p $(THEOS_STAGING_DIR)/Applications/SilhouetteClassic.app
	@cp resources/Info.plist $(THEOS_STAGING_DIR)/Applications/SilhouetteClassic.app/Info.plist
	@cp resources/icons/*.png $(THEOS_STAGING_DIR)/Applications/SilhouetteClassic.app/ 2>/dev/null || true
	@chmod 0755 layout/DEBIAN/postinst layout/DEBIAN/postrm
