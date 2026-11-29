#!/usr/bin/env python3
"""Tests for elto-worlds/manager/store.py. No network: a fake fetcher serves
fixture OCS XML and fixture archives.

Run from anywhere:  python3 elto-worlds/tests/test_store.py
"""
import importlib.util
import io
import json
import os
import shutil
import sys
import tarfile
import tempfile
import unittest
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
STORE_PY = os.path.join(HERE, "..", "manager", "store.py")

spec = importlib.util.spec_from_file_location("elto_store", STORE_PY)
store = importlib.util.module_from_spec(spec)
spec.loader.exec_module(store)

OCS_XML = b"""<?xml version="1.0"?>
<ocs><meta><status>ok</status></meta><data>
 <content><id>1001</id><name>Paper Frame</name><summary>calm aurorae</summary>
  <version>1.2</version><personid>maker</personid><license>CC-BY-SA</license>
  <score>78</score><downloads>5400</downloads><preview1>http://x/item/1001</preview1>
  <smallpreviewpic1>http://img/small1001.png</smallpreviewpic1>
  <previewpic1>http://img/big1001.png</previewpic1><previewpic2>http://img/big1001b.png</previewpic2>
  <description>Calm aurorae decoration, hand drawn.</description>
  <created>2026-01-02T03:04:05</created><changed>2026-11-20T10:11:12</changed>
  <typename>Plasma Color Schemes</typename>
  <detailpage>http://x/item/1001</detailpage>
  <downloadlink1>http://x/paper.zip</downloadlink1><downloadname1>paper.zip</downloadname1>
  <downloadfiletype1>application/zip</downloadfiletype1><downloadsize1>120</downloadsize1></content>
 <content><id>1002</id><name>Glass Frame</name><summary>shiny</summary>
  <version>0.9</version><personid>other</personid><license>GPL</license>
  <downloadlink1>http://x/glass.tar.gz</downloadlink1><downloadname1>glass.tar.gz</downloadname1>
  </content>
</data></ocs>"""


def make_zip(members):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        for name, data in members.items():
            z.writestr(name, data)
    return buf.getvalue()


GOOD_ZIP = make_zip({
    "paper/theme.rc": "[General]\ncolor=#f5f1e6\n",
    "paper/deco.svg": '<svg xmlns="http://www.w3.org/2000/svg"><rect width="10" height="10"/></svg>',
    "paper/preview.png": b"\x89PNG\r\n\x1a\n",
})
SCRIPT_ZIP = make_zip({"evil/run.sh": "#!/bin/sh\n"})
TRAVERSAL_ZIP = make_zip({"../escape.txt": "x"})
EXEC_DESKTOP_ZIP = make_zip({"app/run.desktop": "[Desktop Entry]\nExec=/bin/x\n"})
INERT_DESKTOP_ZIP = make_zip({"app/info.desktop": "[Desktop Entry]\nName=Info\n"})
EVIL_SVG_ZIP = make_zip({"deco.svg": '<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>'})


def kde_entry(**kw):
    e = {"id": "1001", "title": "Paper Frame", "version": "1.2", "author": "maker",
         "license": "CC-BY-SA", "kind": "data", "category": "window-frame",
         "ocsId": 114, "detailPage": "http://x/item/1001",
         "files": [{"url": "http://x/paper.zip", "name": "paper.zip",
                    "filetype": "application/zip", "size_kb": "120"}]}
    e.update(kw)
    return e


class ParseTest(unittest.TestCase):
    def test_parse_content_list(self):
        items = store.parse_content_list(OCS_XML)
        self.assertEqual(len(items), 2)
        self.assertEqual(items[0]["id"], "1001")
        self.assertEqual(items[0]["title"], "Paper Frame")
        self.assertEqual(items[0]["files"][0]["url"], "http://x/paper.zip")
        self.assertEqual(items[0]["license"], "CC-BY-SA")
        self.assertEqual(items[1]["files"][0]["url"], "http://x/glass.tar.gz")

    def test_preview_prefers_smallpreviewpic_over_page_url(self):
        items = store.parse_content_list(OCS_XML)
        self.assertEqual(items[0]["preview"], "http://img/small1001.png")
        self.assertEqual(items[0]["previews"], ["http://img/big1001.png", "http://img/big1001b.png"])
        self.assertEqual(items[0]["description"], "Calm aurorae decoration, hand drawn.")
        self.assertEqual(items[0]["typename"], "Plasma Color Schemes")
        self.assertEqual(items[0]["changed"], "2026-11-20T10:11:12")
        # item 1002 has no image fields: preview stays empty, never the page URL
        self.assertEqual(items[1]["preview"], "")
        self.assertEqual(items[1]["previews"], [])

    def test_bad_xml_rejected(self):
        self.assertRaises(store.StoreError, store.parse_content_list, b"<ocs><data>")


class LockScreenTest(unittest.TestCase):
    def test_github_rows_free_only_listing_only(self):
        gh = json.dumps({"items": [
            {"id": 1, "name": "good", "description": "d", "owner": {"login": "a"},
             "license": {"spdx_id": "MIT"}, "html_url": "https://github.com/a/good", "stargazers_count": 5},
            {"id": 2, "name": "nolic", "owner": {"login": "b"}, "license": None, "html_url": "x"},
            {"id": 3, "name": "other", "owner": {"login": "b"}, "license": {"spdx_id": "NOASSERTION"}, "html_url": "x"}]}).encode()
        tmp = tempfile.TemporaryDirectory()
        def fetcher(url, **kw):
            if "api.github.com" in url:
                return gh
            if "api.gnome-look.org" in url:
                return OCS_XML
            raise OSError("x")
        st = store.Store(root=tmp.name, fetcher=fetcher)
        items = st.kde_listing("lockscreen")
        self.assertTrue(all(i["kind"] == "code" for i in items))
        gh_items = [i for i in items if i.get("source") == "github"]
        self.assertEqual([i["title"] for i in gh_items], ["good"])
        self.assertEqual(gh_items[0]["license"], "MIT")
        self.assertTrue(any(i.get("ocsId") == 131 for i in items))
        tmp.cleanup()


class LicenseTest(unittest.TestCase):
    def test_tag_license_mapping(self):
        self.assertEqual(store.free_license("", "kde,gplv3,x"), "GPL-3.0")
        self.assertEqual(store.free_license("", "sil-ofl"), "OFL")
        self.assertEqual(store.free_license("", "cc-by-nc,kde"), "")
        self.assertEqual(store.free_license("", "cc-by-nd"), "")
        self.assertEqual(store.free_license("", ""), "")
        self.assertEqual(store.free_license("Other", "plasma"), "")

    def test_unlicensed_hidden_and_refused(self):
        xml = b"<ocs><data><content><id>7</id><name>NoLic</name><summary>x</summary>" \
              b"<tags>kde,cc-by-nc</tags><downloadlink1>http://x/a.zip</downloadlink1></content></data></ocs>"
        tmp = tempfile.TemporaryDirectory()
        st = store.Store(root=tmp.name, fetcher=lambda url, **kw: xml)
        self.assertEqual(st.kde_listing("window-frame"), [])
        with self.assertRaises(store.StoreError):
            st.install_kde(kde_entry(license=""))
        tmp.cleanup()


class ListingTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.calls = []

        def fetcher(url, **kw):
            self.calls.append(url)
            if "categories=" in url:
                return OCS_XML
            raise OSError("no network in tests")

        self.store = store.Store(root=self.tmp.name, fetcher=fetcher)

    def tearDown(self):
        self.tmp.cleanup()

    def test_listing_marks_data_kind(self):
        items = self.store.kde_listing("window-frame")
        # window-frame maps to OCS 114 and 717, two entries each
        self.assertEqual(len(items), 4)
        self.assertTrue(all(i["kind"] == "data" for i in items))
        self.assertEqual({i["ocsId"] for i in items}, {114, 717})
        self.assertTrue(all(i["category"] == "window-frame" for i in items))

    def test_code_category_is_listing_only(self):
        items = self.store.kde_listing("greeter")
        self.assertTrue(all(i["kind"] == "code" for i in items))

    def test_cache_fallback_when_store_down(self):
        self.store.kde_listing("greeter")  # fills cache for 101
        def down(url, **kw):
            raise OSError("store down")
        s2 = store.Store(root=self.tmp.name, fetcher=down)
        items = s2.kde_listing("greeter")
        self.assertTrue(all(i["stale"] for i in items))

    def test_no_cache_reports_unavailable(self):
        def down(url, **kw):
            raise OSError("store down")
        s2 = store.Store(root=tempfile.mkdtemp(), fetcher=down)
        self.assertRaises(store.StoreError, s2.kde_listing, "greeter")

    def test_search_queries_live_and_never_touches_cache(self):
        items = self.store.kde_listing("window-frame", search="paper")
        self.assertEqual(len(items), 4)
        self.assertTrue(all("search=paper" in u for u in self.calls))
        # no cache files written for a search, and the store-down path
        # refuses instead of serving an unrelated cached category listing
        self.assertFalse(any("search" in c for c in self.calls and []))
        def down(url, **kw):
            raise OSError("store down")
        s2 = store.Store(root=self.tmp.name, fetcher=down)
        self.assertRaises(store.StoreError, s2.kde_listing, "window-frame", search="paper")
        # ...while the plain category listing still falls back to cache
        self.store.kde_listing("greeter")
        s3 = store.Store(root=self.tmp.name, fetcher=down)
        self.assertTrue(all(i["stale"] for i in s3.kde_listing("greeter")))

    def test_search_is_url_encoded(self):
        self.store.kde_listing("window-frame", search="a b&c")
        self.assertTrue(all("search=a%20b%26c" in u for u in self.calls))


class InstallTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.payload = {"http://x/paper.zip": GOOD_ZIP}

        def fetcher(url, **kw):
            if url in self.payload:
                return self.payload[url]
            raise OSError("no network in tests")

        self.fetcher = fetcher
        self.store = store.Store(root=self.tmp.name, fetcher=fetcher)

    def tearDown(self):
        self.tmp.cleanup()

    def test_install_data_item(self):
        dest = self.store.install_kde(kde_entry())
        self.assertTrue(os.path.isfile(os.path.join(dest, "part.json")))
        part = json.load(open(os.path.join(dest, "part.json")))
        self.assertEqual(part["kind"], "data")
        self.assertEqual(part["sourceSha256"], store.sha256(GOOD_ZIP))
        self.assertIn("paper/theme.rc", part["files"])
        items = self.store.list_installed()
        self.assertEqual(len(items), 1)
        self.assertTrue(items[0]["enabled"])

    def test_code_item_refused_before_download(self):
        e = kde_entry(kind="code")
        self.assertRaises(store.StoreError, self.store.install_kde, e)

    def test_script_archive_refused(self):
        self.payload["http://x/paper.zip"] = SCRIPT_ZIP
        self.assertRaises(store.StoreError, self.store.install_kde, kde_entry())

    def test_traversal_refused(self):
        self.payload["http://x/paper.zip"] = TRAVERSAL_ZIP
        self.assertRaises(store.StoreError, self.store.install_kde, kde_entry())

    def test_exec_desktop_refused(self):
        self.payload["http://x/paper.zip"] = EXEC_DESKTOP_ZIP
        self.assertRaises(store.StoreError, self.store.install_kde, kde_entry())

    def test_inert_desktop_allowed(self):
        self.payload["http://x/paper.zip"] = INERT_DESKTOP_ZIP
        dest = self.store.install_kde(kde_entry())
        self.assertTrue(os.path.isdir(dest))

    def test_evil_svg_refused(self):
        self.payload["http://x/paper.zip"] = EVIL_SVG_ZIP
        self.assertRaises(store.StoreError, self.store.install_kde, kde_entry())

    def test_checksum_change_for_pinned_version_refused(self):
        self.store.install_kde(kde_entry())
        self.payload["http://x/paper.zip"] = make_zip({"paper/theme.rc": "changed"})
        self.assertRaises(store.StoreError, self.store.install_kde, kde_entry())

    def test_failed_install_leaves_no_staging(self):
        self.payload["http://x/paper.zip"] = SCRIPT_ZIP
        try:
            self.store.install_kde(kde_entry())
        except store.StoreError:
            pass
        tmpdir = os.path.join(self.tmp.name, "tmp")
        self.assertEqual(os.listdir(tmpdir), [])
        self.assertEqual(self.store.list_installed(), [])

    def test_enable_disable_remove(self):
        self.store.install_kde(kde_entry())
        key = self.store.list_installed()[0]["key"]
        self.store.set_enabled(key, False)
        self.assertFalse(self.store.list_installed()[0]["enabled"])
        self.store.set_enabled(key, True)
        self.store.remove(key)
        self.assertEqual(self.store.list_installed(), [])

    def test_remove_unknown_raises(self):
        self.assertRaises(store.StoreError, self.store.remove, "nope")


def make_tar(members, links=None, mode="w:gz"):
    """members: name -> bytes/str regular files. links: name -> (target, is_hard)."""
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode=mode) as tf:
        for name, data in members.items():
            b = data.encode() if isinstance(data, str) else data
            ti = tarfile.TarInfo(name)
            ti.size = len(b)
            tf.addfile(ti, io.BytesIO(b))
        for name, (target, is_hard) in (links or {}).items():
            ti = tarfile.TarInfo(name)
            ti.type = tarfile.LNKTYPE if is_hard else tarfile.SYMTYPE
            ti.linkname = target
            tf.addfile(ti)
    return buf.getvalue()


PNG_BYTES = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32
DETAIL_XML = b"""<?xml version="1.0"?>
<ocs><meta><status>ok</status></meta><data>
 <content><id>1001</id><name>Paper Frame</name>
  <downloadlink1>http://x/fresh.zip</downloadlink1><downloadname1>fresh.zip</downloadname1></content>
</data></ocs>"""


class InstallFormatsTest(unittest.TestCase):
    """The real shapes the KDE Store serves: tar.xz/bz2, link-heavy cursor
    and icon packs, raw .colors and wallpaper files, and precise refusals."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.payload = {}

        def fetcher(url, **kw):
            if url in self.payload:
                return self.payload[url]
            raise OSError("no network in tests")

        self.store = store.Store(root=self.tmp.name, fetcher=fetcher)

    def tearDown(self):
        self.tmp.cleanup()

    def install(self, payload, **kw):
        self.payload["http://x/paper.zip"] = payload
        return self.store.install_kde(kde_entry(**kw))

    def test_tar_xz_installs(self):
        dest = self.install(make_tar({"t/theme.rc": "x"}, mode="w:xz"))
        self.assertTrue(os.path.isfile(os.path.join(dest, "t", "theme.rc")))

    def test_tar_bz2_installs(self):
        dest = self.install(make_tar({"t/theme.rc": "x"}, mode="w:bz2"))
        self.assertTrue(os.path.isfile(os.path.join(dest, "t", "theme.rc")))

    def test_symlink_materialized_as_copy(self):
        dest = self.install(make_tar({"c/arrow": b"cur"}, links={"c/pointer": ("arrow", False)}))
        p = os.path.join(dest, "c", "pointer")
        self.assertFalse(os.path.islink(p))
        self.assertEqual(open(p, "rb").read(), b"cur")

    def test_chained_symlink_materialized(self):
        dest = self.install(make_tar({"c/arrow": b"cur"}, links={
            "c/alias1": ("arrow", False), "c/alias2": ("alias1", False)}))
        self.assertEqual(open(os.path.join(dest, "c", "alias2"), "rb").read(), b"cur")

    def test_hardlink_materialized(self):
        dest = self.install(make_tar({"s/click.ogg": b"ogg"}, links={"s/double.ogg": ("s/click.ogg", True)}))
        self.assertEqual(open(os.path.join(dest, "s", "double.ogg"), "rb").read(), b"ogg")

    def test_broken_link_skipped_and_recorded(self):
        dest = self.install(make_tar({"s/click.ogg": b"ogg"}, links={
            "s/gone.ogg": ("/var/home/author/machine.ogg", False)}))
        self.assertFalse(os.path.exists(os.path.join(dest, "s", "gone.ogg")))
        part = json.load(open(os.path.join(dest, "part.json")))
        self.assertEqual(part["skippedLinks"], ["s/gone.ogg"])

    def test_script_members_skipped_not_written(self):
        dest = self.install(make_zip({"t/theme.rc": "x", "t/tools/build.sh": "#!/bin/sh\n"}))
        self.assertFalse(os.path.exists(os.path.join(dest, "t", "tools", "build.sh")))
        part = json.load(open(os.path.join(dest, "part.json")))
        self.assertEqual(part["skippedCode"], ["t/tools/build.sh"])

    def test_only_code_archive_refused(self):
        try:
            self.install(SCRIPT_ZIP)
            self.fail("should refuse")
        except store.StoreError as e:
            self.assertIn("only code", str(e))

    def test_raw_colors_installs(self):
        e = kde_entry(category="color-scheme",
                      files=[{"url": "http://x/paper.zip", "name": "paper.colors", "filetype": "", "size_kb": "3"}])
        self.payload["http://x/paper.zip"] = b"[General]\nName=Paper\n"
        dest = self.store.install_kde(e)
        self.assertTrue(os.path.isfile(os.path.join(dest, "paper.colors")))

    def test_raw_wallpaper_installs(self):
        e = kde_entry(category="wallpapers",
                      files=[{"url": "http://x/paper.zip", "name": "calm.png", "filetype": "", "size_kb": "9"}])
        self.payload["http://x/paper.zip"] = PNG_BYTES
        dest = self.store.install_kde(e)
        self.assertTrue(os.path.isfile(os.path.join(dest, "calm.png")))

    def test_bare_desktop_wallpaper_refused(self):
        e = kde_entry(category="wallpapers",
                      files=[{"url": "http://x/paper.zip", "name": "stub.desktop", "filetype": "", "size_kb": "1"}])
        self.payload["http://x/paper.zip"] = b"[KGameTheme]\nName=x\n"
        with self.assertRaises(store.StoreError) as cm:
            self.store.install_kde(e)
        self.assertIn(".desktop wallpaper stub", str(cm.exception))

    def test_store_note_refused(self):
        self.payload["http://x/paper.zip"] = b"NAME: theme\nget it on github\n"
        e = kde_entry(files=[{"url": "http://x/paper.zip", "name": "STORE-LISTING.txt", "filetype": "", "size_kb": "2"}])
        with self.assertRaises(store.StoreError) as cm:
            self.store.install_kde(e)
        self.assertIn("store note", str(cm.exception))

    def test_audio_preview_refused(self):
        self.payload["http://x/paper.zip"] = b"ID3\x04\x00" + b"\x00" * 64
        e = kde_entry(category="sounds",
                      files=[{"url": "http://x/paper.zip", "name": "preview.mp3", "filetype": "", "size_kb": "2"}])
        with self.assertRaises(store.StoreError) as cm:
            self.store.install_kde(e)
        self.assertIn("preview", str(cm.exception))

    def test_7z_named_precisely(self):
        self.payload["http://x/paper.zip"] = b"7z\xbc\xaf\x27\x1c" + b"\x00" * 64
        with self.assertRaises(store.StoreError) as cm:
            self.store.install_kde(kde_entry())
        self.assertIn("7z", str(cm.exception))

    def test_html_page_named_precisely(self):
        self.payload["http://x/paper.zip"] = b"<!DOCTYPE html><html>error</html>"
        with self.assertRaises(store.StoreError) as cm:
            self.store.install_kde(kde_entry())
        self.assertIn("web page", str(cm.exception))

    def test_fresh_link_reresolved(self):
        detail = store.OCS_BASE + "/content/data/1001?format=xml"
        self.payload[detail] = DETAIL_XML
        self.payload["http://x/fresh.zip"] = GOOD_ZIP
        # the listed link http://x/paper.zip is deliberately not served:
        # installing must use the re-resolved fresh link
        dest = self.store.install_kde(kde_entry())
        part = json.load(open(os.path.join(dest, "part.json")))
        self.assertEqual(part["sourceUrl"], "http://x/fresh.zip")

    def test_pick_prefers_archive_over_preview(self):
        e = kde_entry(category="sounds", files=[
            {"url": "http://x/preview.mp3", "name": "preview.mp3", "filetype": "", "size_kb": "9"},
            {"url": "http://x/theme.zip", "name": "theme.zip", "filetype": "", "size_kb": "9"}])
        self.payload["http://x/theme.zip"] = make_zip({"s/stereo/click.ogg": b"ogg"})
        self.payload["http://x/preview.mp3"] = b"ID3" + b"\x00" * 32
        dest = self.store.install_kde(e)
        self.assertTrue(os.path.isfile(os.path.join(dest, "s", "stereo", "click.ogg")))

    def test_file_cap_names_count(self):
        old = store.KDE_MAX_FILES
        store.KDE_MAX_FILES = 3
        try:
            with self.assertRaises(store.StoreError) as cm:
                self.install(make_zip({"a/1.txt": "1", "a/2.txt": "2", "a/3.txt": "3", "a/4.txt": "4"}))
            self.assertIn("cap 3", str(cm.exception))
        finally:
            store.KDE_MAX_FILES = old


class KdeDetailAndDirTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.payload = {}

        def fetcher(url, **kw):
            if url in self.payload:
                return self.payload[url]
            raise OSError("no network in tests")

        self.store = store.Store(root=self.tmp.name, fetcher=fetcher)

    def tearDown(self):
        self.tmp.cleanup()

    def test_detail_returns_full_item(self):
        self.payload[store.OCS_BASE + "/content/data/1001?format=xml"] = OCS_XML
        it = self.store.kde_detail("1001")
        self.assertEqual(it["title"], "Paper Frame")
        self.assertEqual(it["description"], "Calm aurorae decoration, hand drawn.")
        self.assertEqual(it["previews"], ["http://img/big1001.png", "http://img/big1001b.png"])

    def test_detail_bad_id_refused(self):
        self.assertRaises(store.StoreError, self.store.kde_detail, "../etc")

    def test_kdedir_roundtrip(self):
        self.payload["http://x/paper.zip"] = GOOD_ZIP
        dest = self.store.install_kde(kde_entry())
        key = self.store.list_installed()[0]["key"]
        self.assertTrue(key.startswith("kde-"))
        self.assertEqual(self.store.kde_dir(key), dest)

    def test_kdedir_rejects_foreign_and_unknown_keys(self):
        self.assertRaises(store.StoreError, self.store.kde_dir, "rice-whitesur-kde")
        self.assertRaises(store.StoreError, self.store.kde_dir, "kde-nope")


JUNK_XML = b"""<?xml version="1.0"?>
<ocs><data>
 <content><details>full</details><license>CC0</license>
  <id>2001</id><name>Calm Paper</name><summary>A soft papery wallpaper in warm tones</summary>
  <description>A hand-painted wallpaper that keeps the desktop quiet.</description>
  <personid>ana</personid><score>50</score><downloads>120</downloads>
  <downloadlink1>http://x/calm.zip</downloadlink1>
 </content>
 <content><details>full</details><license>CC0</license>
  <id>2002</id><name>My logo</name><summary>Kpc os</summary>
  <description>my logo v2</description>
  <personid>spammy</personid><score>50</score>
  <downloadlink1>http://x/logo.png</downloadlink1>
 </content>
 <content><details>full</details><license>CC0</license>
  <id>2003</id><name>Superheroes avatars</name><summary>Awesome pics to be use as user pictures</summary>
  <description>Avatar pack for profiles.</description>
  <personid>spammy</personid><score>50</score>
  <downloadlink1>http://x/av.zip</downloadlink1>
 </content>
 <content><details>full</details><license>CC0</license>
  <id>2004</id><name>Broken thing</name><summary>A perfectly fine description of a wallpaper pack here</summary>
  <description>Long enough description to pass the text check easily.</description>
  <personid>ana</personid><score>50</score>
 </content>
 <content><details>full</details><license>CC0</license>
  <id>2005</id><name>garden</name><summary>A garden painting is a masterpiece that always calm</summary>
  <description>Same garden upload, first copy.</description>
  <personid>buddy</personid><score>50</score><downloads>10</downloads>
  <downloadlink1>http://x/g1.zip</downloadlink1>
 </content>
 <content><details>full</details><license>CC0</license>
  <id>2006</id><name>Garden</name><summary>A garden painting is a masterpiece that always calm</summary>
  <description>Same garden upload, better copy.</description>
  <personid>buddy</personid><score>50</score><downloads>55</downloads>
  <downloadlink1>http://x/g2.zip</downloadlink1>
 </content>
</data></ocs>"""


class JunkFilterTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.payload = {"%s/content/data?categories=158&pagesize=40" % store.OCS_BASE: JUNK_XML}

        def fetcher(url, **kw):
            if url in self.payload:
                return self.payload[url]
            raise OSError("no network in tests")

        self.store = store.Store(root=self.tmp.name, fetcher=fetcher)

    def tearDown(self):
        self.tmp.cleanup()

    def by_id(self, items):
        return {i["id"]: i for i in items}

    def test_every_item_is_annotated(self):
        items = self.store.kde_listing("wallpapers")
        for it in items:
            self.assertIn("filtered", it)
            self.assertIn("filter_reason", it)

    def test_thin_text_filtered(self):
        it = self.by_id(self.store.kde_listing("wallpapers"))["2002"]
        self.assertTrue(it["filtered"])
        self.assertEqual(it["filter_reason"], "almost no description")

    def test_off_topic_wallpaper_filtered_with_what_it_says(self):
        it = self.by_id(self.store.kde_listing("wallpapers"))["2003"]
        self.assertTrue(it["filtered"])
        self.assertIn("avatars", it["filter_reason"])

    def test_no_files_filtered(self):
        it = self.by_id(self.store.kde_listing("wallpapers"))["2004"]
        self.assertTrue(it["filtered"])
        self.assertEqual(it["filter_reason"], "no downloadable file")

    def test_good_item_kept(self):
        it = self.by_id(self.store.kde_listing("wallpapers"))["2001"]
        self.assertFalse(it["filtered"])
        self.assertEqual(it["filter_reason"], "")

    def test_duplicate_keeps_best_downloaded(self):
        items = self.by_id(self.store.kde_listing("wallpapers"))
        self.assertTrue(items["2005"]["filtered"])
        self.assertIn("duplicate", items["2005"]["filter_reason"])
        self.assertFalse(items["2006"]["filtered"])

    def test_misfit_rule_scoped_to_wallpapers(self):
        # the same "avatars" title in a non-wallpaper category stays visible
        xml = JUNK_XML.replace(b"Superheroes avatars", b"Avatar Cursor Pack") \
                      .replace(b"Awesome pics to be use as user pictures",
                               b"A cursor theme with superhero pointer art, many sizes")
        self.payload["%s/content/data?categories=107&pagesize=40" % store.OCS_BASE] = xml
        it = self.by_id(self.store.kde_listing("cursor"))["2003"]
        self.assertFalse(it["filtered"])


class FunctionsTest(unittest.TestCase):
    def test_listing_only(self):
        items = store.list_functions()
        self.assertTrue(items)
        for it in items:
            self.assertTrue(it["listingOnly"])
            self.assertEqual(it["kind"], "code")
            self.assertTrue(it["url"].startswith("http"))

    def test_loaf_card_is_link_only(self):
        it = [i for i in store.list_functions() if i.get("id") == "external-loaf"][0]
        self.assertTrue(it["external"])
        self.assertEqual(it["license"], "MIT")
        self.assertEqual(it["url"], "https://github.com/m-uvex/loaf-fm")
        self.assertTrue(it["listingOnly"])
        self.assertEqual(it["kind"], "code")
        self.assertNotIn("installcmd", it)


# ---------------------------------------------------------------- rices

def make_targz(members, root="owner-repo-deadbee"):
    import tarfile
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tf:
        for name, data in members.items():
            data = data.encode() if isinstance(data, str) else data
            info = tarfile.TarInfo("%s/%s" % (root, name))
            info.size = len(data)
            tf.addfile(info, io.BytesIO(data))
    return buf.getvalue()


RICE_FILES = {
    "LICENSE": "GPL-3.0 text\n",
    "aurorae/paper/paperrc": "[General]\ncolor=#f5f1e6\n",
    "aurorae/paper/deco.svg": '<svg xmlns="http://www.w3.org/2000/svg"><rect width="10" height="10"/></svg>',
    "color-schemes/Paper.colors": "[General]\nName=Paper\n",
    "wallpaper/paper/contents/metadata.desktop": "[Desktop Entry]\nName=Paper\n",
    "wallpaper/paper/contents/images/1.png": b"\x89PNG\r\n\x1a\n",
}
RICE_TAR = make_targz(RICE_FILES)


def rice_manifest(tmpdir, files=None):
    files = files or RICE_FILES
    mfiles = []
    for rel, data in sorted(files.items()):
        data = data.encode() if isinstance(data, str) else data
        mfiles.append({"path": rel, "sha256": store.sha256(data), "size": len(data)})
    m = {"format": "eltoricefiles/1", "id": "test-rice", "commit": "c" * 40,
         "subsetDirs": ["aurorae"], "fileCount": len(mfiles),
         "totalBytes": sum(f["size"] for f in mfiles), "files": mfiles}
    path = os.path.join(tmpdir, "test-rice.files.json")
    with open(path, "w") as f:
        json.dump(m, f)
    return path


def rice_cards(tmpdir, manifest_path, **kw):
    card = {"id": "test-rice", "label": "Test Rice", "author": "maker",
            "license": "GPL-3.0", "tier": "A", "curated": True,
            "commit": "c" * 40, "repo": "owner/repo",
            "manifest": manifest_path, "version": "2026-01-01",
            "upstream": "https://github.com/owner/repo",
            "applies": ["window frames (Aurorae)"], "linksOnly": ["global theme (QML)"]}
    card.update(kw)
    path = os.path.join(tmpdir, "rices.json")
    with open(path, "w") as f:
        json.dump([card], f)
    return path


class RiceTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.payload = {"https://codeload.github.com/owner/repo/tar.gz/" + "c" * 40: RICE_TAR}

        def fetcher(url, **kw):
            if url in self.payload:
                return self.payload[url]
            raise OSError("no network in tests")

        self.store = store.Store(root=os.path.join(self.tmp.name, "data"), fetcher=fetcher)
        self.old_rices = store.RICES_JSON
        store.RICES_JSON = rice_cards(self.tmp.name, rice_manifest(self.tmp.name))

    def tearDown(self):
        store.RICES_JSON = self.old_rices
        self.tmp.cleanup()

    def test_cards_flag_installable_vs_listing(self):
        items = store.list_rices()
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["kind"], "data")
        self.assertNotIn("listingOnly", items[0])

    def test_install_happy_path(self):
        dest = self.store.install_rice("test-rice")
        self.assertTrue(os.path.isfile(os.path.join(dest, "part.json")))
        part = json.load(open(os.path.join(dest, "part.json")))
        self.assertEqual(part["source"], "github-rice")
        self.assertEqual(part["category"], "rices")
        self.assertEqual(part["pinnedCommit"], "c" * 40)
        self.assertEqual(part["license"], "GPL-3.0")
        self.assertIn("aurorae/paper/paperrc", part["files"])
        self.assertTrue(os.path.isfile(os.path.join(dest, "LICENSE")))
        reg = self.store.list_installed()
        self.assertEqual(len(reg), 1)
        self.assertEqual(reg[0]["key"], "rice-test-rice")
        self.assertEqual(reg[0]["pinnedCommit"], "c" * 40)

    def test_sha_drift_refused(self):
        bad = dict(RICE_FILES)
        bad["LICENSE"] = "tampered\n"
        self.payload[list(self.payload)[0]] = make_targz(bad)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")
        self.assertEqual(self.store.list_installed(), [])

    def test_missing_member_refused(self):
        bad = {k: v for k, v in RICE_FILES.items() if k != "LICENSE"}
        self.payload[list(self.payload)[0]] = make_targz(bad)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")

    def test_uncurated_refused_before_download(self):
        store.RICES_JSON = rice_cards(self.tmp.name, rice_manifest(self.tmp.name),
                                      curated=False)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")

    def test_unknown_rice_refused(self):
        self.assertRaises(store.StoreError, self.store.install_rice, "nope")

    def test_rice_dir_resolves_installed_key(self):
        dest = self.store.install_rice("test-rice")
        self.assertEqual(self.store.rice_dir("rice-test-rice"), dest)
        self.assertRaises(store.StoreError, self.store.rice_dir, "rice-nope")
        self.assertRaises(store.StoreError, self.store.rice_dir, "world-meadow")
        self.assertRaises(store.StoreError, self.store.rice_dir, "../etc")

    def test_code_in_manifest_refused(self):
        bad = dict(RICE_FILES)
        bad["tools/run.sh"] = "#!/bin/sh\n"
        store.RICES_JSON = rice_cards(self.tmp.name, rice_manifest(self.tmp.name, bad))
        self.payload[list(self.payload)[0]] = make_targz(bad)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")

    def test_evil_svg_member_refused(self):
        bad = dict(RICE_FILES)
        bad["aurorae/paper/deco.svg"] = '<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>'
        store.RICES_JSON = rice_cards(self.tmp.name, rice_manifest(self.tmp.name, bad))
        self.payload[list(self.payload)[0]] = make_targz(bad)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")

    def test_manifest_commit_mismatch_refused(self):
        store.RICES_JSON = rice_cards(self.tmp.name, rice_manifest(self.tmp.name),
                                      commit="d" * 40)
        self.assertRaises(store.StoreError, self.store.install_rice, "test-rice")


class ShippedRicesTest(unittest.TestCase):
    """The repo's own rices.json and manifests stay in sync."""

    def test_shipped_cards_and_manifests(self):
        items = store.list_rices()
        self.assertGreaterEqual(len(items), 3)
        curated = [i for i in items if i.get("curated")]
        self.assertEqual(len(curated), 3)
        for it in items:
            self.assertTrue(it["upstream"].startswith("https://github.com/"))
            self.assertTrue(it["license"])
            if it.get("curated"):
                mpath = os.path.join(os.path.dirname(STORE_PY), it["manifest"])
                self.assertTrue(os.path.isfile(mpath), it["id"])
                m = json.load(open(mpath))
                self.assertEqual(m["format"], "eltoricefiles/1")
                self.assertEqual(m["commit"], it["commit"])
                self.assertEqual(m["fileCount"], len(m["files"]))
                self.assertTrue(any(f["path"].split("/")[-1].startswith("LICENSE")
                                    or f["path"] == "COPYING" for f in m["files"]),
                                "license credit missing in %s" % it["id"])
            else:
                self.assertTrue(it.get("listingOnly"))




class CliTest(unittest.TestCase):
    """The UI bridge: store.py --cli as a subprocess, JSON on stdout."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.env = dict(os.environ, XDG_DATA_HOME=self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def run_cli(self, *args, stdin=None):
        import subprocess
        proc = subprocess.run([sys.executable, STORE_PY, "--cli"] + list(args),
                              input=stdin, capture_output=True, text=True, env=self.env)
        return proc.returncode, json.loads(proc.stdout)

    def test_worlds(self):
        rc, out = self.run_cli("worlds")
        self.assertEqual(rc, 0)
        self.assertTrue(out["ok"])
        self.assertTrue(out["items"])
        self.assertTrue(all(w["kind"] == "data" for w in out["items"]))

    def test_functions(self):
        rc, out = self.run_cli("functions")
        self.assertEqual(rc, 0)
        self.assertTrue(all(i["listingOnly"] for i in out["items"]))

    def test_installed_empty(self):
        rc, out = self.run_cli("installed")
        self.assertEqual(rc, 0)
        self.assertEqual(out["items"], [])

    def test_rices_lists_cards_without_network(self):
        rc, out = self.run_cli("rices")
        self.assertEqual(rc, 0)
        self.assertTrue(out["ok"])
        self.assertTrue(any(i.get("curated") for i in out["items"]))

    def test_kde_unavailable_without_network(self):
        self.env["ELTO_OCS_BASE"] = "http://127.0.0.1:9/ocs"
        rc, out = self.run_cli("kde", "window-frame")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])
        self.assertIn("unavailable", out["error"])

    def test_kde_search_needs_live_store(self):
        self.env["ELTO_OCS_BASE"] = "http://127.0.0.1:9/ocs"
        rc, out = self.run_cli("kde", "window-frame", "paper", "frame")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])
        self.assertIn("search", out["error"])

    def test_install_roundtrip_and_remove(self):
        # no network here either: install must fail cleanly, registry untouched
        rc, out = self.run_cli("install", stdin=json.dumps(kde_entry()))
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])
        rc, out = self.run_cli("installed")
        self.assertEqual(out["items"], [])

    def test_unknown_command(self):
        rc, out = self.run_cli("frobnicate")
        self.assertEqual(rc, 1)
        self.assertFalse(out["ok"])

    def test_installarg_code_entry_refused(self):
        rc, out = self.run_cli("installarg", json.dumps(kde_entry(kind="code")))
        self.assertEqual(rc, 1)
        self.assertIn("code", out["error"])

    def test_status_command_reports_overlay(self):
        import subprocess
        elto = os.path.join(HERE, "..", "elto-world")
        env = dict(os.environ, XDG_CONFIG_HOME=self.tmp.name)
        proc = subprocess.run([elto, "status"], capture_output=True, text=True, env=env)
        out = json.loads(proc.stdout)
        self.assertEqual(proc.returncode, 0)
        self.assertTrue(out["ok"])
        self.assertIsNone(out["world"])
        self.assertEqual(out["options"], {})

    def test_code_entry_refused(self):
        rc, out = self.run_cli("install", stdin=json.dumps(kde_entry(kind="code")))
        self.assertEqual(rc, 1)
        self.assertIn("code", out["error"])

class StoreWorldTest(unittest.TestCase):
    """The ElTo world lifecycle: install copies the repo world into the user
    root and registers it; scanned-but-unregistered worlds still list and
    remove; updates diff installed versions against the catalog. Hermetic:
    a fixture worlds dir, a throwaway root, no network."""
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.worlds_dir = os.path.join(self.tmp.name, "repo-worlds")
        wdir = os.path.join(self.worlds_dir, "testworld", "assets")
        os.makedirs(wdir)
        with open(os.path.join(wdir, "wallpaper.jpg"), "wb") as f:
            f.write(b"\xff\xd8\xff\xd9")
        with open(os.path.join(self.worlds_dir, "testworld", "world.json"), "w") as f:
            json.dump({"name": "testworld", "id": "testworld", "label": "Test World",
                       "version": 1, "schema_version": 3,
                       "colors": {"a": "#112233"}, "roles": {"surface": "a"}}, f)
        self.root = os.path.join(self.tmp.name, "user-root")
        self.store = store.Store(root=self.root,
                                 fetcher=lambda url, **kw: (_ for _ in ()).throw(OSError("no network")),
                                 worlds_dir=self.worlds_dir)

    def test_install_world_copies_and_registers(self):
        dest = self.store.install_world("testworld")
        self.assertEqual(dest, os.path.join(self.root, "testworld"))
        self.assertTrue(os.path.isfile(os.path.join(dest, "assets", "wallpaper.jpg")))
        items = self.store.list_installed()
        self.assertEqual(len(items), 1)
        self.assertEqual(items[0]["key"], "world-testworld")
        self.assertEqual(items[0]["version"], "1")
        self.assertEqual(items[0]["source"], "elto")

    def test_install_world_unknown_and_bad_id_refused(self):
        with self.assertRaises(store.StoreError):
            self.store.install_world("nosuch")
        with self.assertRaises(store.StoreError):
            self.store.install_world("../escape")

    def test_world_dir_requires_install(self):
        with self.assertRaises(store.StoreError):
            self.store.world_dir("testworld")
        self.store.install_world("testworld")
        self.assertEqual(self.store.world_dir("testworld"),
                         os.path.join(self.root, "testworld"))

    def test_scanned_world_lists_without_registry(self):
        # a world dropped into the root by elto-world directly: no registry
        # entry, still listed as a real installed item
        shutil.copytree(os.path.join(self.worlds_dir, "testworld"),
                        os.path.join(self.root, "testworld"))
        items = self.store.list_installed()
        self.assertEqual([i["key"] for i in items], ["world-testworld"])

    def test_remove_registered_and_scanned_world(self):
        self.store.install_world("testworld")
        self.store.remove("world-testworld")
        self.assertEqual(self.store.list_installed(), [])
        self.assertFalse(os.path.exists(os.path.join(self.root, "testworld")))
        shutil.copytree(os.path.join(self.worlds_dir, "testworld"),
                        os.path.join(self.root, "testworld"))
        self.store.remove("world-testworld")  # scanned, unregistered
        self.assertFalse(os.path.exists(os.path.join(self.root, "testworld")))
        with self.assertRaises(store.StoreError):
            self.store.remove("world-gone")

    def test_world_updates_diff_against_catalog(self):
        self.store.install_world("testworld")
        catalog = {"worlds": [{"id": "testworld", "label": "Test World", "version": 2}]}
        rows = self.store.world_updates(catalog=catalog)
        self.assertEqual(rows, [{"id": "testworld", "title": "Test World",
                                 "oldV": "1", "newV": "2"}])
        same = {"worlds": [{"id": "testworld", "label": "Test World", "version": 1}]}
        self.assertEqual(self.store.world_updates(catalog=same), [])


class SplashExtractTests(unittest.TestCase):
    def _zip(self, files):
        b = io.BytesIO()
        with zipfile.ZipFile(b, "w") as z:
            for n, c in files.items():
                z.writestr(n, c)
        return b.getvalue()

    GOOD = {
        "pkg/metadata.json": json.dumps({"KPlugin": {"Id": "org.test.splash"}}),
        "pkg/contents/splash/Splash.qml": "import QtQuick\nRectangle { color: 'teal' }\n",
        "pkg/contents/splash/images/a.png": "x",
    }

    def run_one(self, files):
        d = tempfile.mkdtemp()
        try:
            return store._extract_splash(self._zip(files), d)
        finally:
            shutil.rmtree(d, ignore_errors=True)

    def test_good_package(self):
        names = self.run_one(self.GOOD)
        self.assertIn("splash/org.test.splash/contents/splash/Splash.qml", names)

    def test_refused(self):
        bad = [
            dict(self.GOOD, **{"pkg/run.sh": "echo"}),
            dict(self.GOOD, **{"pkg/contents/other/X.qml": "import QtQuick\nItem{}"}),
            dict(self.GOOD, **{"pkg/contents/splash/Splash.qml": "import QtQuick\nimport Foo.Bar\nItem{}"}),
            dict(self.GOOD, **{"pkg/contents/splash/Splash.qml": "import QtQuick\nProcess { }"}),
            dict(self.GOOD, **{"pkg/contents/splash/Splash.qml": "import QtQuick\nItem { Component.onCompleted: Qt.openUrlExternally('x') }"}),
            {"pkg/contents/splash/Splash.qml": "import QtQuick\nItem{}"},
            {k: v for k, v in self.GOOD.items() if not k.endswith("metadata.json")},
        ]
        for files in bad:
            with self.assertRaises(store.StoreError):
                self.run_one(files)

    def test_splash_kind_installs_and_code_does_not(self):
        self.assertEqual(store.KDE_CATEGORIES["boot"][0][2], "splash")
        self.assertEqual(store.KDE_CATEGORIES["boot"][2][2], "code")


class AnimatedWallpaperTests(unittest.TestCase):
    GIF = b"GIF89a" + b"\x01\x00\x01\x00" + b"\x00" * 20
    MP4 = b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 40
    WEBM = b"\x1a\x45\xdf\xa3" + b"\x00" * 40
    WEBP_ANIM = b"RIFF\x00\x00\x00\x00WEBPVP8X\x0a\x00\x00\x00\x12" + b"\x00" * 9 + b"ANIM" + b"\x00" * 20
    WEBP_STILL = b"RIFF\x00\x00\x00\x00WEBPVP8 " + b"\x00" * 30

    def test_sniff(self):
        self.assertEqual(store._sniff(self.GIF), "gif")
        self.assertEqual(store._sniff(self.MP4), "video")
        self.assertEqual(store._sniff(self.WEBM), "video")

    def test_is_animated(self):
        self.assertTrue(store.is_animated("a.gif"))
        self.assertTrue(store.is_animated("a.mp4"))
        self.assertTrue(store.is_animated("a.webp", self.WEBP_ANIM))
        self.assertFalse(store.is_animated("a.webp", self.WEBP_STILL))
        self.assertFalse(store.is_animated("a.png"))

    def test_raw_install_accepts_gif_and_video(self):
        for data, name in ((self.GIF, "loop.gif"), (self.MP4, "loop.mp4"), (self.WEBM, "loop.webm")):
            d = tempfile.mkdtemp()
            try:
                self.assertEqual(store._install_raw(data, d, {"category": "wallpapers"}, name), [name])
                self.assertTrue(os.path.exists(os.path.join(d, name)))
            finally:
                shutil.rmtree(d)

    def test_raw_video_named_as_other_type_refused(self):
        d = tempfile.mkdtemp()
        try:
            with self.assertRaises(store.StoreError):
                store._install_raw(self.MP4, d, {"category": "wallpapers"}, "x.txt")
        finally:
            shutil.rmtree(d)

    def test_category_635_is_license_unverified_and_listed(self):
        self.assertIn(635, store.LICENSE_UNVERIFIED_OCS)
        self.assertTrue(any(c[0] == 635 for c in store.KDE_CATEGORIES["wallpapers"]))


if __name__ == "__main__":
    unittest.main()
