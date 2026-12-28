/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

package com.perol.pixez.document

import java.io.File

/**
 * Resolves [name] relative to [baseDir] and verifies via [File.canonicalFile]
 * that the destination stays strictly inside [baseDir].
 *
 * Returns `null` if [name] is empty, contains null bytes, is absolute, contains
 * `..` segments, or resolves to [baseDir] itself or outside [baseDir].
 */
internal fun resolveSafeTargetFile(baseDir: File, name: String): File? {
    if (name.isEmpty() || name.contains('\u0000')) {
        return null
    }
    val normalizedName = name.replace('\\', '/')
    if (normalizedName.startsWith("/")) {
        return null
    }
    val segments = normalizedName.split('/')
    if (segments.any { it == ".." }) {
        return null
    }
    return try {
        val canonicalBase = baseDir.canonicalFile
        val canonicalTarget = File(canonicalBase, normalizedName).canonicalFile
        val basePrefix = if (canonicalBase.path.endsWith(File.separator)) {
            canonicalBase.path
        } else {
            canonicalBase.path + File.separator
        }
        if (canonicalTarget.path == canonicalBase.path ||
            !canonicalTarget.path.startsWith(basePrefix)
        ) {
            null
        } else {
            canonicalTarget
        }
    } catch (_: Exception) {
        null
    }
}

/**
 * Validates a relative SAF document path (e.g. `image.png` or `artist_123/image.png`),
 * rejecting traversal segments, leading slashes, backslashes, and null bytes.
 */
internal fun isSafeRelativeDocumentName(name: String): Boolean {
    if (name.isEmpty() ||
        name.contains('\u0000') ||
        name.contains('\\') ||
        name.startsWith("/")
    ) {
        return false
    }
    val segments = name.split('/')
    return segments.isNotEmpty() &&
        segments.none { it.isEmpty() || it == "." || it == ".." }
}
