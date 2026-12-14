// Java 8's own Nashorn host exercises the JRE without a host compiler.
var System = Java.type('java.lang.System');
var File = Java.type('java.io.File');
function requireCheck(value, label) {
    if (!value) throw new Error(label);
}
requireCheck(System.getProperty('java.specification.version') === '1.8', 'expected Java 8');
requireCheck(Java.type('java.lang.ClassLoader').getSystemClassLoader() instanceof Java.type('java.net.URLClassLoader'), 'legacy class loader');
requireCheck(System.getenv('FONTCONFIG_FILE') === System.getenv('JAVA_HOME') + '/conf/fonts/fonts.conf', 'fontconfig path');
var img = new java.awt.image.BufferedImage(120, 64, java.awt.image.BufferedImage.TYPE_INT_RGB);
var painter = img.createGraphics();
painter.setFont(new java.awt.Font('DejaVu Sans', java.awt.Font.PLAIN, 18));
painter.drawString('Java 8', 5, 30);
painter.dispose();
var count = 0;
for (var y = 0; y < 64; ++y)
    for (var x = 0; x < 120; ++x)
        if ((img.getRGB(x, y) & 0xffffff) !== 0) ++count;
requireCheck(count > 20, 'glyphs');
var out = new File(System.getenv('HOME'), 'render.jpg');
requireCheck(javax.imageio.ImageIO.write(img, 'jpg', out), 'jpeg write');
requireCheck(javax.imageio.ImageIO.read(out).getWidth() === 120, 'jpeg read');
var command = Java.to([System.getenv('JAVA_HOME') + '/bin/java', '-version'], 'java.lang.String[]');
var child = new java.lang.ProcessBuilder(command).inheritIO().start();
requireCheck(child.waitFor() === 0, 'child JVM');
print('JAVA8_SMOKE_OK');
