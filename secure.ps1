# 1. 检查 Java
if (-not (Get-Command java -ErrorAction SilentlyContinue)) {
    Write-Host "请先安装 JDK 17+ 并把 java 加入 PATH" -ForegroundColor Red
    exit 1
}

# 2. 下载 CFR（一次性）
$CFR = "cfr.jar"
if (-not (Test-Path $CFR)) {
    Invoke-WebRequest -Uri "https://github.com/leibnitz27/cfr/releases/download/0.152/cfr-0.152.jar" -OutFile $CFR
}

# 3. 清理旧目录
if (Test-Path "secure-build") { Remove-Item -Recurse -Force "secure-build" }
New-Item -ItemType Directory -Path "secure-build\src-mio","secure-build\src-loader","secure-build\build\mio","secure-build\build\loader" | Out-Null

# 4. 反编译
Write-Host "== 反编译 mio.jar =="
java -jar $CFR mio.jar --outputdir secure-build\src-mio

Write-Host "== 反编译 mio-loader.jar =="
java -jar $CFR mio-loader.jar --outputdir secure-build\src-loader

# 5. 快速安全补丁（直接替换字符串）
(Get-Content secure-build\src-mio\io\github\twonick\mio\utils\NativeLoader.java) `
    -replace 'Runtime\.getRuntime $$\.exec $"chmod \+x .*"$', `
             'Files.setPosixFilePermissions(tmp, java.nio.file.attribute.PosixFilePermission.ownerRead(), java.nio.file.attribute.PosixFilePermission.ownerWrite(), java.nio.file.attribute.PosixFilePermission.ownerExecute());' `
    | Set-Content secure-build\src-mio\io\github\twonick\mio\utils\NativeLoader.java

(Get-Content secure-build\src-loader\com\example\lib\NativeBridge.java) `
    -replace 'System\.loadLibrary $"evil"$', `
             'throw new SecurityException("Native library loading disabled");' `
    | Set-Content secure-build\src-loader\com\example\lib\NativeBridge.java

# 6. 编译（简单示例：直接 javac）
Write-Host "== 编译 =="
Get-ChildItem secure-build\src-mio -Filter *.java -Recurse | % {
    & javac -d secure-build\build\mio $_.FullName
}
Get-ChildItem secure-build\src-loader -Filter *.java -Recurse | % {
    & javac -d secure-build\build\loader $_.FullName
}

# 7. 打包
Write-Host "== 打包 jar =="
jar cfe mio-secure.jar io.github.twonick.mio.Main -C secure-build\build\mio .
jar cfe mio-loader-secure.jar com.example.lib.Loader -C secure-build\build\loader .

Write-Host "✅ 完成！生成 mio-secure.jar 和 mio-loader-secure.jar" -ForegroundColor Green
