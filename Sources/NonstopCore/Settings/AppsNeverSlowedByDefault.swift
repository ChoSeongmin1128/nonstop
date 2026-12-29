// 덮어 둔 맥에 들어오는 길이 느려지지 않게 하는 원격 접속과 VPN 앱, 에이전트가 도는 앱
// 식별자는 Homebrew cask, App Store, 공식 저장소에서 확인한 것만 넣음
enum AppsNeverSlowedByDefault {
    static let identifiers: Set<String> = [
        "com.t3tools.t3code",
        // 원격 접속: RustDesk, Parsec, AnyDesk, TeamViewer, Splashtop Streamer, Jump Desktop Connect, Screens Connect
        "com.carriez.rustdesk", "tv.parsec.www", "com.philandro.anydesk", "com.teamviewer.TeamViewer", "com.splashtop.Splashtop-Streamer", "com.p5sys.jump.connect", "com.edovia.Screens-Connect",
        // Tailscale은 홈페이지에서 받은 것과 App Store의 것이 다름
        "io.tailscale.ipn.macsys", "io.tailscale.ipn.macos",
        // VPN: WireGuard, ZeroTier, Twingate, Cloudflare WARP, OpenVPN Connect, Tunnelblick, Viscosity
        "com.wireguard.macos", "com.zerotier.ZeroTier-One", "com.twingate.macos", "com.cloudflare.1dot1dot1dot1.macos", "org.openvpn.client.app", "net.tunnelblick.tunnelblick", "com.viscosityvpn.Viscosity",
        // VPN: NordVPN, ExpressVPN, Proton VPN, Mullvad VPN
        "com.nordvpn.macos", "com.express.vpn", "ch.protonvpn.mac", "net.mullvad.vpn",
    ]
}
