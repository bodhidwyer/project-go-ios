import SwiftUI

/// The Stride mark, drawn from the same paths as the supplied SVG
/// (Resources/Stride/Branding/StrideLogo-black.svg), so it stays sharp at any
/// size and needs no image asset.
struct StrideMark: Shape {
    func path(in rect: CGRect) -> Path {
        // The SVG's own viewBox for the mark.
        let box = CGRect(x: -43.35, y: -82.84, width: 2133.78, height: 2127.43)
        let scale = min(rect.width / box.width, rect.height / box.height)
        let dx = rect.midX - box.midX * scale
        let dy = rect.midY - box.midY * scale
        var path = Path()
        for d in Self.paths {
            path.addPath(SVGPathParser.parse(d), transform: CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: dx, ty: dy))
        }
        return path
    }

    static let paths = [
        "M 2048 1446.52 C 2046.04 1458.35 2045.9 1471.79 2044.55 1483.84 C 2013.44 1761.51 1786.37 1999.32 1507.26 2033.35 C 1455.89 2039.61 1400.66 2037.15 1348.54 2037.15 L 1108 2037.14 L 913.266 2036.9 C 829.044 2036.65 768.147 2044.59 697.271 1987.74 C 644.853 1945.11 611.19 1883.66 603.479 1816.53 C 590.434 1700.77 661.131 1587 774.068 1552.98 C 808.173 1542.7 840.825 1544.08 875.786 1544.1 L 942.685 1544.15 L 1266.59 1544.21 L 1358.05 1544.17 C 1373.07 1544.19 1398.29 1545 1412.08 1543.34 C 1453.78 1538.35 1489.52 1517.73 1515.62 1485.03 C 1539.67 1455.3 1550.71 1417.13 1546.25 1379.14 C 1539.81 1325.11 1504.98 1278.45 1454.33 1257.19 C 1419.73 1242.66 1379.9 1244.84 1343.05 1244.86 L 1240.5 1244.92 L 794.98 1243.12 L 672.916 1243.06 C 607.257 1243.03 558.612 1243.38 493.368 1228.88 C 403.172 1208.84 318.731 1169.74 246.122 1113.37 C 112.421 1009.59 22.9074 856.465 5.21209 687.638 C 2.00594 661.995 2.08888 636.667 1.59543 610.924 C -0.907655 480.339 42.6122 337.233 124.647 234.419 C 149.37 202.834 177.149 173.765 207.581 147.635 C 304.538 65.4105 432.123 14.2075 559.635 14.713 C 596.17 14.8578 632.735 14.5945 669.276 14.5878 L 945.419 14.5723 L 1142.74 14.4337 C 1228.61 14.3399 1294.97 5.94717 1367.09 63.9184 C 1417.5 105.054 1449.67 164.398 1456.63 229.089 C 1469.43 349.151 1386.46 466.78 1265.81 489.586 C 1244.19 493.673 1216.99 492.063 1194.7 492.059 L 1118.41 492.021 L 782.148 492.034 L 679.455 491.959 C 665.392 491.943 651.317 491.95 637.265 491.974 C 594.72 492.047 549.261 511.372 522.164 544.658 C 500.281 571.541 487.887 608.584 491.667 643.241 C 497.434 700.114 536.614 748.043 591.205 765.004 C 626.58 776.312 676.535 770.538 714.48 771.914 C 743.069 772.951 772.698 772.914 801.299 772.915 L 1189.07 773.02 L 1336.5 773.36 C 1376.82 773.391 1417.93 772.789 1457.86 776.334 C 1747.67 802.065 1987.46 1029.32 2037.78 1314.6 C 2042.95 1343.87 2044.7 1370.68 2048 1400.2 L 2048 1446.52 z",
        "M 251.235 2042 C 236.099 2040.49 210.73 2037.19 195.963 2032.54 C 145.926 2016.81 102.51 1989.86 69.2133 1949.38 C 25.6512 1896.42 3.33866 1830.02 10.2409 1761.61 C 17.1549 1693.08 53.7756 1629.59 107.175 1586.62 C 161.354 1543.69 230.472 1524.27 299.079 1532.68 C 365.167 1540.38 425.007 1578.27 465.745 1629.72 C 584.79 1780.09 499.032 2001.21 312.611 2037.58 C 301.695 2039.71 291.163 2040.32 280.529 2042 L 251.235 2042 z",
        "M 2048 271.771 C 2039.73 325.36 2030.59 357.385 1997.85 402.702 C 1960.31 454.646 1900.07 492.714 1836.62 502.76 C 1770.97 513.6 1703.7 497.973 1649.54 459.302 C 1597.87 421.821 1552.58 356.632 1544.24 291.987 C 1515.79 71.4197 1765.61 -82.842 1948.07 55.5875 C 1994.2 91.3009 2026.84 141.627 2040.62 198.317 C 2044.09 212.185 2046.06 227.019 2048 241.221 L 2048 271.771 z",
    ]
}

/// The non-transparent version of the logo for in-app branding: the white
/// mark on a black tile, like the supplied black PNG. It looks the same in
/// light and dark mode.
struct StrideLogoTile: View {
    var size: CGFloat = 72

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
            .fill(Color.black)
            .overlay {
                StrideMark()
                    .fill(Color.white)
                    .padding(size * 0.2)
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.25), radius: size * 0.08, y: size * 0.04)
            .accessibilityLabel("Stride")
    }
}

/// Logo tile plus the word "Stride", for headers.
struct StrideWordmark: View {
    var size: CGFloat = 36

    var body: some View {
        HStack(spacing: size * 0.3) {
            StrideLogoTile(size: size)
            Text("Stride")
                .font(.system(size: size * 0.72, weight: .bold, design: .rounded))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stride")
    }
}

/// Reads the small subset of SVG path syntax the logo uses: absolute
/// M, L, C and Z with space-separated numbers.
enum SVGPathParser {
    static func parse(_ d: String) -> Path {
        var path = Path()
        var tokens = d.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\n" })[...]
        var command: Character = "M"

        func number() -> CGFloat {
            guard let token = tokens.popFirst(), let value = Double(token) else { return 0 }
            return CGFloat(value)
        }
        func point() -> CGPoint {
            let x = number()
            return CGPoint(x: x, y: number())
        }

        while let token = tokens.first {
            if let letter = token.first, letter.isLetter {
                command = letter
                tokens.removeFirst()
                if command == "z" || command == "Z" {
                    path.closeSubpath()
                    continue
                }
            }
            switch command {
            case "M": path.move(to: point()); command = "L"
            case "L": path.addLine(to: point())
            case "C":
                let c1 = point(), c2 = point(), end = point()
                path.addCurve(to: end, control1: c1, control2: c2)
            default: tokens.removeFirst()
            }
        }
        return path
    }
}
