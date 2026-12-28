package com.perol.pixez.document

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.nio.file.Files

class PathSecurityTest {
    @get:Rule
    val tempFolder = TemporaryFolder()

    @Test
    fun allowsNormalAndSingleFolderPaths() {
        val baseDir = tempFolder.newFolder("pixez")

        val flat = resolveSafeTargetFile(baseDir, "12345_p0.jpg")
        assertNotNull(flat)
        assertEquals(File(baseDir, "12345_p0.jpg").canonicalFile, flat)

        val singleFolder = resolveSafeTargetFile(baseDir, "artist_123/12345_p0.png")
        assertNotNull(singleFolder)
        assertEquals(File(baseDir, "artist_123/12345_p0.png").canonicalFile, singleFolder)

        val sanity = resolveSafeTargetFile(baseDir, "sanity/12345_p0.png")
        assertNotNull(sanity)
        assertEquals(File(baseDir, "sanity/12345_p0.png").canonicalFile, sanity)
    }

    @Test
    fun rejectsTraversalAndAbsolutePaths() {
        val baseDir = tempFolder.newFolder("pixez")
        tempFolder.newFolder("pixez_evil")

        val malicious = listOf(
            "",
            ".",
            "..",
            "../pixez_traversal_marker.png",
            "/etc/marker.png",
            "subdir/../../marker.png",
            "..\\pixez_traversal_marker.png",
            "subdir\\..\\..\\marker.png",
            "../pixez_evil/marker.png",
            "image\u0000.png",
        )

        for (name in malicious) {
            assertNull("Expected '$name' to be rejected", resolveSafeTargetFile(baseDir, name))
        }
    }

    @Test
    fun rejectsSymlinkEscape() {
        val baseDir = tempFolder.newFolder("pixez")
        val outsideDir = tempFolder.newFolder("outside")
        val linkPath = File(baseDir, "escape").toPath()
        Files.createSymbolicLink(linkPath, outsideDir.toPath())

        assertNull(resolveSafeTargetFile(baseDir, "escape/marker.png"))
    }

    @Test
    fun validatesSafeRelativeDocumentNames() {
        assertTrue(isSafeRelativeDocumentName("12345_p0.jpg"))
        assertTrue(isSafeRelativeDocumentName("artist_123/12345_p0.png"))
        assertTrue(isSafeRelativeDocumentName("sanity/12345_p0.png"))

        assertFalse(isSafeRelativeDocumentName(""))
        assertFalse(isSafeRelativeDocumentName("."))
        assertFalse(isSafeRelativeDocumentName(".."))
        assertFalse(isSafeRelativeDocumentName("../pixez_traversal_marker.png"))
        assertFalse(isSafeRelativeDocumentName("/etc/marker.png"))
        assertFalse(isSafeRelativeDocumentName("subdir/../../marker.png"))
        assertFalse(isSafeRelativeDocumentName("subdir\\marker.png"))
        assertFalse(isSafeRelativeDocumentName("bad\u0000name.png"))
    }
}
