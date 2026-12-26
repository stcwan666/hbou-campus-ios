"""在 macOS 构建前给 Flutter 生成的 ios/ 工程写入 HBOU 配置。"""
from pathlib import Path
import plistlib
import re

ROOT = Path(__file__).resolve().parent.parent
IOS = ROOT / 'ios'
INFO = IOS / 'Runner' / 'Info.plist'
PBX = IOS / 'Runner.xcodeproj' / 'project.pbxproj'


def patch_info():
    with INFO.open('rb') as f:
        d = plistlib.load(f)
    d['CFBundleDisplayName'] = '河小东校园'
    d['CFBundleName'] = '河小东校园'
    d['CFBundleShortVersionString'] = '1.3.14'
    d['CFBundleVersion'] = '31'
    # 教务系统 http://219.148.95.56:10000 为明文 HTTP，必须放开 ATS
    d['NSAppTransportSecurity'] = {
        'NSAllowsArbitraryLoads': True,
        'NSAllowsArbitraryLoadsInWebContent': True,
        'NSAllowsLocalNetworking': True,
    }
    d['NSPhotoLibraryUsageDescription'] = '用于上传社区头像和帖子图片'
    d['NSCameraUsageDescription'] = '用于拍摄社区头像和帖子图片'
    with INFO.open('wb') as f:
        plistlib.dump(d, f)
    print('patched Info.plist')


def patch_pbx():
    txt = PBX.read_text(encoding='utf-8')
    txt = re.sub(r'PRODUCT_BUNDLE_IDENTIFIER = [^;]+;',
                 'PRODUCT_BUNDLE_IDENTIFIER = com.hbou.campus.ios;', txt)
    txt = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [^;]+;',
                 'IPHONEOS_DEPLOYMENT_TARGET = 14.0;', txt)
    txt = re.sub(r'CURRENT_PROJECT_VERSION = [^;]+;',
                 'CURRENT_PROJECT_VERSION = 31;', txt)
    txt = re.sub(r'MARKETING_VERSION = [^;]+;',
                 'MARKETING_VERSION = 1.3.14;', txt)
    PBX.write_text(txt, encoding='utf-8')
    print('patched project.pbxproj')


if __name__ == '__main__':
    patch_info()
    patch_pbx()
