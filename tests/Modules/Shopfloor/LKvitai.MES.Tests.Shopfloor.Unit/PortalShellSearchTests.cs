using System.Globalization;
using System.Security.Claims;
using FluentAssertions;
using LKvitai.MES.BuildingBlocks.Search;
using LKvitai.MES.Modules.Portal.WebUI.Models;
using LKvitai.MES.Modules.Portal.WebUI.Resources;
using LKvitai.MES.Modules.Portal.WebUI.Services;
using Microsoft.Extensions.Localization;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Xunit;

namespace LKvitai.MES.Tests.Shopfloor.Unit;

/// <summary>
/// Portal "Search everything" (issue #375): Scanning screens listed by the Portal relay, and screen
/// results filtered by the signed-in user's roles.
/// </summary>
public class PortalShellSearchTests
{
    private static readonly IStringLocalizer<PortalResources> Text = new StringLocalizer<PortalResources>(
        new ResourceManagerStringLocalizerFactory(Options.Create(new LocalizationOptions()), NullLoggerFactory.Instance));

    private static ModuleCard Tile(string key, string? url, string[]? roles = null, bool visible = true)
        => new(1, key, key, "Mobile", key, ModuleStatus.Pilot, url, IsVisible: visible, RequiredRoles: roles);

    private static ClaimsPrincipal User(params string[] roles)
        => new(new ClaimsIdentity(roles.Select(r => new Claim(ClaimTypes.Role, r)), "test"));

    [Fact]
    public void ScanningScreen_ShouldLinkToTheRealScanningUrl_WhenThereIsNoScanningTile()
    {
        var original = CultureInfo.CurrentUICulture;
        CultureInfo.CurrentUICulture = new CultureInfo("lt");
        try
        {
            var screen = PortalShellSearch.ScanningScreen([], Text, "Portal");

            screen.Should().NotBeNull();
            ScreenSearch.Match([screen!], "scanning", 8, "/portal").Should().ContainSingle()
                .Which.Url.Should().Be("/scan/", "a rooted screen is not prefixed with the Portal path base");
        }
        finally
        {
            CultureInfo.CurrentUICulture = original;
        }
    }

    [Fact]
    public void ScanningScreen_ShouldBeLeftToTheTile_WhenTheTileExistsEvenIfHidden()
        => PortalShellSearch.ScanningScreen([Tile("scanning", "/scan/", visible: false)], Text, "Portal").Should().BeNull();

    [Fact]
    public void Tiles_ShouldCarryTheirRequiredRoles()
    {
        var tiles = PortalShellSearch.Tiles([Tile("open", "/open/"), Tile("restricted", "/restricted/", ["Finance"])], Text, "Portal").ToList();

        ScreenSearch.Match(tiles, "restricted", 8, user: User("Operator")).Should().BeEmpty();
        ScreenSearch.Match(tiles, "restricted", 8, user: User("Finance")).Should().ContainSingle().Which.Url.Should().Be("/restricted/");
        ScreenSearch.Match(tiles, "open", 8, user: User()).Should().ContainSingle();
    }

    [Theory]
    [InlineData("PortalAdmin", true)]
    [InlineData("WarehouseAdmin", true)]
    [InlineData("Admin", true)]
    [InlineData("Operator", false)]
    public void ScreenSearch_ShouldHideRoleRestrictedScreensFromOtherUsers(string role, bool expected)
    {
        var screens = new[]
        {
            new ScreenEntry("cms/tiles", "Tiles", null, ["Tiles"], AnyRole: PortalShellSearch.CmsRoles),
            new ScreenEntry("home", "Tiles home", null, ["Tiles home"]),
        };

        var urls = ScreenSearch.Match(screens, "tiles", 8, "/portal", User(role)).Select(x => x.Url);

        urls.Contains("/portal/cms/tiles").Should().Be(expected);
        urls.Should().Contain("/portal/home");
        ScreenSearch.Match(screens, "tiles", 8, "/portal", user: null).Select(x => x.Url).Should().Equal("/portal/home");
    }
}
