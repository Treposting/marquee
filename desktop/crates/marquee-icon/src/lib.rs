//! Marquee's icon, drawn from the same geometry as `site/assets/logo.svg` (a 512×512 canvas):
//! a yellow tile with two viewfinder corners, an outlined square and a filled square. For the
//! holidays, the app icon has a Christmas edition (`site/assets/logo-christmas.svg`); `EDITION`
//! picks which one the app and installer use.

use std::fs::{self, File};
use std::io;
use std::path::Path;

use tiny_skia::{
    Color, FillRule, GradientStop, LineCap, LineJoin, LinearGradient, Mask, Paint, Path as SkPath,
    PathBuilder, Pixmap, Point, RadialGradient, Rect, Shader, SpreadMode, Stroke, Transform,
};

/// Which app icon to draw.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Edition {
    /// The year-round icon.
    Standard,
    /// Candy-cane corners, a gold ribbon and a present on a snowy pine tile.
    Christmas,
}

/// The app icon in use. Set back to `Standard` after the holidays.
pub const EDITION: Edition = Edition::Christmas;

fn yellow() -> Color {
    Color::from_rgba8(0xFF, 0xCF, 0x1A, 255)
}

fn ink() -> Color {
    Color::from_rgba8(0x1D, 0x1D, 0x1F, 255)
}

/// Which way the icon is drawn.
#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Style {
    /// The app icon: ink marks on the yellow tile.
    App,
    /// A tray icon for a dark taskbar: yellow marks, no tile.
    TrayLight,
    /// A tray icon for a light taskbar: ink marks, no tile.
    TrayDark,
}

/// Renders the icon as straight (not premultiplied) RGBA, `size`×`size` pixels.
pub fn render(size: u32, style: Style) -> Pixmap {
    if style == Style::App {
        return render_app(size, EDITION);
    }
    render_marks(size, style)
}

/// The app icon in a given edition.
pub fn render_app(size: u32, edition: Edition) -> Pixmap {
    match edition {
        Edition::Standard => render_marks(size, Style::App),
        Edition::Christmas => christmas(size),
    }
}

fn render_marks(size: u32, style: Style) -> Pixmap {
    let mut pixmap = Pixmap::new(size, size).expect("non-zero size");
    let scale = size as f32 / 512.0;
    let t = Transform::from_scale(scale, scale);
    let mark = match style {
        Style::App | Style::TrayDark => ink(),
        Style::TrayLight => yellow(),
    };

    if style == Style::App {
        fill(&mut pixmap, &round_rect(16.0, 16.0, 480.0, 480.0, 116.0), yellow(), t);
    }

    // Tray icons have no tile, so the marks grow to fill the square and stay legible at 16 px.
    let t = if style == Style::App {
        t
    } else {
        t.pre_translate(256.0, 256.0).pre_scale(1.3, 1.3).pre_translate(-256.0, -256.0)
    };

    let mut corner = PathBuilder::new();
    corner.move_to(112.0, 196.0);
    corner.line_to(112.0, 128.0);
    corner.quad_to(112.0, 112.0, 128.0, 112.0);
    corner.line_to(196.0, 112.0);
    corner.move_to(400.0, 316.0);
    corner.line_to(400.0, 384.0);
    corner.quad_to(400.0, 400.0, 384.0, 400.0);
    corner.line_to(316.0, 400.0);
    let corners = corner.finish().expect("valid path");
    stroke(&mut pixmap, &corners, mark, 34.0, t);
    stroke(&mut pixmap, &round_rect(166.0, 166.0, 124.0, 124.0, 20.0), mark, 26.0, t);
    fill(&mut pixmap, &round_rect(222.0, 222.0, 124.0, 124.0, 20.0), mark, t);
    pixmap
}

/// Straight RGBA bytes, as tray and window icon APIs want them.
pub fn rgba(size: u32, style: Style) -> Vec<u8> {
    render(size, style)
        .pixels()
        .iter()
        .flat_map(|p| {
            let c = p.demultiply();
            [c.red(), c.green(), c.blue(), c.alpha()]
        })
        .collect()
}

/// Writes the files Tauri's bundler and Windows resources expect: PNGs and a multi-size .ico.
pub fn write_app_icons(dir: &Path) -> io::Result<()> {
    fs::create_dir_all(dir)?;
    for (name, size) in [("32x32.png", 32), ("128x128.png", 128), ("128x128@2x.png", 256), ("icon.png", 512)]
    {
        render(size, Style::App).save_png(dir.join(name)).map_err(io::Error::other)?;
    }
    let mut icon_dir = ico::IconDir::new(ico::ResourceType::Icon);
    for size in [16, 24, 32, 48, 64, 128, 256] {
        let image = ico::IconImage::from_rgba_data(size, size, rgba(size, Style::App));
        icon_dir.add_entry(ico::IconDirEntry::encode(&image)?);
    }
    icon_dir.write(File::create(dir.join("icon.ico"))?)
}

/// Snowflakes outside the mark: x, y, radius, opacity (as in logo-christmas.svg).
const SNOW: &[(f32, f32, f32, f32)] = &[
    (180.0, 105.0, 3.0, 0.35),
    (395.0, 81.0, 8.0, 0.35),
    (433.0, 133.0, 3.0, 0.9),
    (221.0, 144.0, 8.0, 0.9),
    (66.0, 284.0, 4.0, 0.35),
    (462.0, 60.0, 4.0, 0.7),
    (335.0, 85.0, 8.0, 0.5),
    (67.0, 66.0, 4.0, 0.9),
    (383.0, 342.0, 4.0, 0.35),
    (418.0, 355.0, 5.0, 0.35),
    (91.0, 221.0, 5.0, 0.5),
    (443.0, 222.0, 3.0, 0.7),
    (255.0, 384.0, 3.0, 0.35),
    (448.0, 245.0, 3.0, 0.35),
    (423.0, 190.0, 6.0, 0.7),
    (113.0, 91.0, 3.0, 0.5),
    (372.0, 96.0, 4.0, 0.9),
    (209.0, 416.0, 3.0, 0.5),
    (422.0, 394.0, 8.0, 0.7),
    (345.0, 466.0, 6.0, 0.5),
    (105.0, 116.0, 4.0, 0.5),
    (45.0, 399.0, 4.0, 0.7),
    (162.0, 103.0, 8.0, 0.7),
    (94.0, 411.0, 8.0, 0.35),
    (237.0, 416.0, 8.0, 0.9),
    (122.0, 465.0, 6.0, 0.5),
    (87.0, 300.0, 3.0, 0.35),
    (450.0, 305.0, 3.0, 0.5),
    (305.0, 104.0, 5.0, 0.7),
    (90.0, 251.0, 6.0, 0.9),
    (249.0, 77.0, 3.0, 0.7),
    (129.0, 451.0, 5.0, 0.5),
    (338.0, 435.0, 8.0, 0.7),
    (463.0, 413.0, 5.0, 0.7),
    (432.0, 194.0, 4.0, 0.7),
    (381.0, 368.0, 4.0, 0.5),
    (394.0, 360.0, 4.0, 0.5),
    (53.0, 52.0, 5.0, 0.9),
];

fn rgb(hex: u32) -> Color {
    Color::from_rgba8((hex >> 16) as u8, (hex >> 8) as u8, hex as u8, 255)
}

fn vertical(top: u32, bottom: u32, y0: f32, y1: f32) -> Shader<'static> {
    LinearGradient::new(
        Point::from_xy(0.0, y0),
        Point::from_xy(0.0, y1),
        vec![GradientStop::new(0.0, rgb(top)), GradientStop::new(1.0, rgb(bottom))],
        SpreadMode::Pad,
        Transform::identity(),
    )
    .expect("valid gradient")
}

fn shaded(shader: Shader<'static>) -> Paint<'static> {
    Paint { shader, anti_alias: true, ..Paint::default() }
}

fn mask_of(path: &SkPath, size: u32, t: Transform) -> Mask {
    let mut mask = Mask::new(size, size).expect("non-zero size");
    mask.fill_path(path, FillRule::Winding, true, t);
    mask
}

/// The Christmas edition: the original mark's geometry, dressed for the season.
fn christmas(size: u32) -> Pixmap {
    let mut pixmap = Pixmap::new(size, size).expect("non-zero size");
    let scale = size as f32 / 512.0;
    let t = Transform::from_scale(scale, scale);

    // Pine tile with a warm glow, falling snow and a snowy hill, all inside the tile.
    let tile = round_rect(16.0, 16.0, 480.0, 480.0, 116.0);
    let inside = mask_of(&tile, size, t);
    pixmap.fill_path(&tile, &shaded(vertical(0x2E7D52, 0x11432C, 16.0, 496.0)), FillRule::Winding, t, None);
    let glow = RadialGradient::new(
        Point::from_xy(280.0, 280.0),
        Point::from_xy(280.0, 280.0),
        240.0,
        vec![
            GradientStop::new(0.0, Color::from_rgba8(0xFF, 0xE3, 0x8A, 89)),
            GradientStop::new(1.0, Color::from_rgba8(0xFF, 0xE3, 0x8A, 0)),
        ],
        SpreadMode::Pad,
        Transform::identity(),
    )
    .expect("valid gradient");
    pixmap.fill_path(&tile, &shaded(glow), FillRule::Winding, t, None);
    for &(x, y, r, opacity) in SNOW {
        if let Some(flake) = PathBuilder::from_circle(x, y, r) {
            let color = Color::from_rgba(1.0, 1.0, 1.0, opacity).expect("valid color");
            pixmap.fill_path(&flake, &paint(color), FillRule::Winding, t, Some(&inside));
        }
    }
    let mut hill = PathBuilder::new();
    hill.move_to(16.0, 452.0);
    hill.cubic_to(96.0, 426.0, 186.0, 422.0, 266.0, 438.0);
    hill.cubic_to(356.0, 456.0, 426.0, 448.0, 496.0, 428.0);
    hill.line_to(496.0, 496.0);
    hill.line_to(16.0, 496.0);
    hill.close();
    let snow_white = Color::from_rgba(1.0, 1.0, 1.0, 0.95).expect("valid color");
    pixmap.fill_path(
        &hill.finish().expect("valid path"),
        &paint(snow_white),
        FillRule::Winding,
        t,
        Some(&inside),
    );

    // Gold star in the empty corner.
    let gold = rgb(0xFFCF1A);
    let mut star = PathBuilder::new();
    for i in 0..10 {
        let radius = if i % 2 == 0 { 30.0 } else { 12.5 };
        let angle = -std::f32::consts::FRAC_PI_2 + i as f32 * std::f32::consts::PI / 5.0;
        let (x, y) = (404.0 + radius * angle.cos(), 112.0 + radius * angle.sin());
        if i == 0 {
            star.move_to(x, y)
        } else {
            star.line_to(x, y)
        }
    }
    star.close();
    fill(&mut pixmap, &star.finish().expect("valid path"), gold, t);

    // Candy-cane corners: white with red stripes at 45°.
    let red = rgb(0xE3342B);
    let mut corner = PathBuilder::new();
    corner.move_to(112.0, 196.0);
    corner.line_to(112.0, 128.0);
    corner.quad_to(112.0, 112.0, 128.0, 112.0);
    corner.line_to(196.0, 112.0);
    corner.move_to(400.0, 316.0);
    corner.line_to(400.0, 384.0);
    corner.quad_to(400.0, 400.0, 384.0, 400.0);
    corner.line_to(316.0, 400.0);
    let corners = corner.finish().expect("valid path");
    let cane =
        Stroke { width: 34.0, line_cap: LineCap::Round, line_join: LineJoin::Round, ..Stroke::default() };
    let canes = corners.stroke(&cane, 1.0).expect("valid stroke");
    let cane_mask = mask_of(&canes, size, t);
    fill(&mut pixmap, &canes, rgb(0xFFFFFF), t);
    let stripes = t.pre_rotate(45.0);
    for k in -30..30 {
        let stripe =
            PathBuilder::from_rect(Rect::from_xywh(k as f32 * 36.0, -1000.0, 16.0, 2000.0).expect("rect"));
        pixmap.fill_path(&stripe, &paint(red), FillRule::Winding, stripes, Some(&cane_mask));
    }

    // Gold ribbon square.
    stroke(&mut pixmap, &round_rect(166.0, 166.0, 124.0, 124.0, 20.0), gold, 26.0, t);

    // The present: Marquee yellow with a red ribbon and bow.
    let gift = round_rect(222.0, 222.0, 124.0, 124.0, 20.0);
    pixmap.fill_path(&gift, &shaded(vertical(0xFFD84A, 0xF2B90C, 222.0, 346.0)), FillRule::Winding, t, None);
    let gift_mask = mask_of(&gift, size, t);
    for rect in [Rect::from_xywh(273.0, 222.0, 22.0, 124.0), Rect::from_xywh(222.0, 273.0, 124.0, 22.0)] {
        let band = PathBuilder::from_rect(rect.expect("rect"));
        pixmap.fill_path(&band, &paint(red), FillRule::Winding, t, Some(&gift_mask));
    }
    let mut bow = PathBuilder::new();
    bow.move_to(284.0, 224.0);
    bow.cubic_to(262.0, 194.0, 230.0, 196.0, 234.0, 213.0);
    bow.cubic_to(237.0, 226.0, 262.0, 226.0, 284.0, 224.0);
    bow.move_to(284.0, 224.0);
    bow.cubic_to(306.0, 194.0, 338.0, 196.0, 334.0, 213.0);
    bow.cubic_to(331.0, 226.0, 306.0, 226.0, 284.0, 224.0);
    fill(&mut pixmap, &bow.finish().expect("valid path"), red, t);
    if let Some(knot) = PathBuilder::from_circle(284.0, 222.0, 11.0) {
        fill(&mut pixmap, &knot, rgb(0xB8241D), t);
    }
    pixmap
}

fn round_rect(x: f32, y: f32, w: f32, h: f32, r: f32) -> SkPath {
    let mut pb = PathBuilder::new();
    let (right, bottom) = (x + w, y + h);
    pb.move_to(x + r, y);
    pb.line_to(right - r, y);
    pb.quad_to(right, y, right, y + r);
    pb.line_to(right, bottom - r);
    pb.quad_to(right, bottom, right - r, bottom);
    pb.line_to(x + r, bottom);
    pb.quad_to(x, bottom, x, bottom - r);
    pb.line_to(x, y + r);
    pb.quad_to(x, y, x + r, y);
    pb.close();
    pb.finish().unwrap_or_else(|| PathBuilder::from_rect(Rect::from_xywh(x, y, w, h).expect("valid rect")))
}

fn paint(color: Color) -> Paint<'static> {
    let mut paint = Paint::default();
    paint.set_color(color);
    paint.anti_alias = true;
    paint
}

fn fill(pixmap: &mut Pixmap, path: &SkPath, color: Color, t: Transform) {
    pixmap.fill_path(path, &paint(color), FillRule::Winding, t, None);
}

fn stroke(pixmap: &mut Pixmap, path: &SkPath, color: Color, width: f32, t: Transform) {
    let stroke = Stroke { width, line_cap: LineCap::Round, line_join: LineJoin::Round, ..Stroke::default() };
    pixmap.stroke_path(path, &paint(color), &stroke, t, None);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn app_icon_has_yellow_tile_and_ink_center() {
        let px: Vec<u8> = render_app(512, Edition::Standard)
            .pixels()
            .iter()
            .flat_map(|p| {
                let c = p.demultiply();
                [c.red(), c.green(), c.blue(), c.alpha()]
            })
            .collect();
        let at = |x: usize, y: usize| &px[(y * 512 + x) * 4..(y * 512 + x) * 4 + 4];
        assert_eq!(at(256, 40), [0xFF, 0xCF, 0x1A, 255]);
        assert_eq!(at(300, 300), [0x1D, 0x1D, 0x1F, 255]);
        assert_eq!(at(2, 2)[3], 0, "corners are transparent");
    }

    #[test]
    fn christmas_icon_has_a_pine_tile_and_a_yellow_present() {
        let icon = render_app(512, Edition::Christmas);
        let at = |x: u32, y: u32| icon.pixel(x, y).unwrap().demultiply();
        let tile = at(256, 60);
        assert!(tile.green() > tile.red() && tile.green() > tile.blue(), "green tile");
        let gift = at(240, 330);
        assert!(gift.red() > 230 && gift.green() > 170 && gift.blue() < 60, "yellow present");
        assert_eq!(at(2, 2).alpha(), 0, "corners are transparent");
    }

    #[test]
    fn writes_bundle_icons() {
        let dir = std::env::temp_dir().join(format!("marquee-icons-{}", std::process::id()));
        write_app_icons(&dir).unwrap();
        for name in ["32x32.png", "128x128.png", "128x128@2x.png", "icon.png", "icon.ico"] {
            assert!(dir.join(name).metadata().unwrap().len() > 0, "{name}");
        }
        fs::remove_dir_all(dir).unwrap();
    }
}
