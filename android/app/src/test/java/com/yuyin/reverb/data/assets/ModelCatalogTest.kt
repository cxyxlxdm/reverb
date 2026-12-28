package com.yuyin.reverb.data.assets

import org.junit.Assert.assertEquals
import org.junit.Test

class ModelCatalogTest {
    @Test fun estimatesFollowManifestChangesAndKeepOneReservePerModel() {
        for (model in ModelCatalog.translationModels + ModelCatalog.asr) {
            val larger = model.copy(files = model.files + ModelCatalog.AssetFile("extra", 12345, ""))
            assertEquals(model.files.sumOf { it.bytes } + 12345, larger.totalBytes)
            assertEquals(larger.totalBytes + 32L * 1024 * 1024, larger.recommendedSpaceBytes)
        }
    }
}
