defmodule AppIde.DeviceTest do
  use ExUnit.Case, async: true

  alias AppIde.Device

  # Common User-Agent strings for testing
  @iphone_ua "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
  @ipad_ua "Mozilla/5.0 (iPad; CPU OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
  @android_phone_ua "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
  @android_tablet_ua "Mozilla/5.0 (Linux; Android 14; SM-X810) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
  @chrome_desktop_ua "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
  @firefox_desktop_ua "Mozilla/5.0 (X11; Linux x86_64; rv:120.0) Gecko/20100101 Firefox/120.0"

  describe "detect/1" do
    test "detects iPhone as mobile" do
      info = Device.detect(@iphone_ua)
      assert info.class == :mobile
      assert info.touch_enabled == true
      assert info.is_ios == true
      assert info.is_android == false
      assert info.supports_hover == false
    end

    test "detects iPad as tablet" do
      info = Device.detect(@ipad_ua)
      assert info.class == :tablet
      assert info.touch_enabled == true
      assert info.is_ios == true
    end

    test "detects Android phone as mobile" do
      info = Device.detect(@android_phone_ua)
      assert info.class == :mobile
      assert info.touch_enabled == true
      assert info.is_android == true
      assert info.is_ios == false
    end

    test "detects Android tablet as tablet" do
      info = Device.detect(@android_tablet_ua)
      assert info.class == :tablet
      assert info.touch_enabled == true
      assert info.is_android == true
    end

    test "detects desktop Chrome as desktop" do
      info = Device.detect(@chrome_desktop_ua)
      assert info.class == :desktop
      assert info.touch_enabled == false
      assert info.supports_hover == true
    end

    test "detects desktop Firefox as desktop" do
      info = Device.detect(@firefox_desktop_ua)
      assert info.class == :desktop
      assert info.touch_enabled == false
    end

    test "defaults to desktop for empty UA" do
      info = Device.detect("")
      assert info.class == :desktop
    end

    test "stores user_agent in result" do
      info = Device.detect(@iphone_ua)
      assert info.user_agent == @iphone_ua
    end

    test "viewport_width is nil by default" do
      info = Device.detect(@chrome_desktop_ua)
      assert info.viewport_width == nil
    end
  end

  describe "classify/1" do
    test "classifies common mobile user agents" do
      assert Device.classify(@iphone_ua) == :mobile
      assert Device.classify(@android_phone_ua) == :mobile
      assert Device.classify("Mozilla/5.0 (compatible; MSIE 10.0; Windows Phone 8.0)") == :mobile
    end

    test "classifies common tablet user agents" do
      assert Device.classify(@ipad_ua) == :tablet
      assert Device.classify(@android_tablet_ua) == :tablet
      assert Device.classify("Mozilla/5.0 (Linux; Android 12; Kindle Fire)") == :tablet
    end

    test "classifies common desktop user agents" do
      assert Device.classify(@chrome_desktop_ua) == :desktop
      assert Device.classify(@firefox_desktop_ua) == :desktop
    end
  end

  describe "ui_defaults/1" do
    test "mobile defaults have sidebar collapsed" do
      defaults = Device.ui_defaults(:mobile)
      assert defaults.sidebar_collapsed == true
      assert defaults.terminal_visible == false
      assert defaults.claude_panel_mode == :overlay
      assert defaults.show_activity_bar == false
      assert defaults.file_tree_mode == :drawer
      assert defaults.min_tap_target_px == 44
    end

    test "tablet defaults have sidebar collapsed but terminal visible" do
      defaults = Device.ui_defaults(:tablet)
      assert defaults.sidebar_collapsed == true
      assert defaults.terminal_visible == true
      assert defaults.claude_panel_mode == :side
      assert defaults.show_activity_bar == true
      assert defaults.min_tap_target_px == 44
    end

    test "desktop defaults have full layout" do
      defaults = Device.ui_defaults(:desktop)
      assert defaults.sidebar_collapsed == false
      assert defaults.terminal_visible == true
      assert defaults.claude_panel_mode == :side
      assert defaults.show_activity_bar == true
      assert defaults.min_tap_target_px == 32
    end
  end

  describe "with_viewport/2" do
    test "narrows desktop to mobile for small viewport" do
      info = Device.detect(@chrome_desktop_ua)
      assert info.class == :desktop

      updated = Device.with_viewport(info, 375)
      assert updated.class == :mobile
      assert updated.viewport_width == 375
    end

    test "narrows desktop to tablet for medium viewport" do
      info = Device.detect(@chrome_desktop_ua)
      updated = Device.with_viewport(info, 768)
      assert updated.class == :tablet
      assert updated.viewport_width == 768
    end

    test "keeps desktop for large viewport" do
      info = Device.detect(@chrome_desktop_ua)
      updated = Device.with_viewport(info, 1920)
      assert updated.class == :desktop
      assert updated.viewport_width == 1920
    end

    test "does not upgrade mobile to desktop" do
      info = Device.detect(@iphone_ua)
      assert info.class == :mobile

      updated = Device.with_viewport(info, 1920)
      # Mobile stays mobile because UA-based class is more constrained
      assert updated.class == :mobile
    end
  end

  describe "mobile?/1" do
    test "detects mobile user agents" do
      assert Device.mobile?(@iphone_ua)
      assert Device.mobile?(@android_phone_ua)
      assert Device.mobile?("iPod touch")
      assert Device.mobile?("BlackBerry")
      assert Device.mobile?("Opera Mini")
      assert Device.mobile?("IEMobile")
    end

    test "rejects non-mobile user agents" do
      refute Device.mobile?(@chrome_desktop_ua)
      refute Device.mobile?(@ipad_ua)
      refute Device.mobile?("")
    end
  end

  describe "tablet?/1" do
    test "detects tablet user agents" do
      assert Device.tablet?(@ipad_ua)
      assert Device.tablet?(@android_tablet_ua)
      assert Device.tablet?("Silk/3.0")
    end

    test "rejects non-tablet user agents" do
      refute Device.tablet?(@iphone_ua)
      refute Device.tablet?(@chrome_desktop_ua)
    end
  end

  describe "ios?/1" do
    test "detects iOS devices" do
      assert Device.ios?(@iphone_ua)
      assert Device.ios?(@ipad_ua)
      assert Device.ios?("iPod touch")
    end

    test "rejects non-iOS devices" do
      refute Device.ios?(@android_phone_ua)
      refute Device.ios?(@chrome_desktop_ua)
    end
  end

  describe "android?/1" do
    test "detects Android devices" do
      assert Device.android?(@android_phone_ua)
      assert Device.android?(@android_tablet_ua)
    end

    test "rejects non-Android devices" do
      refute Device.android?(@iphone_ua)
      refute Device.android?(@chrome_desktop_ua)
    end
  end
end
