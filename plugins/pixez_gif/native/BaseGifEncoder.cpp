/*
 * Copyright (c) 2015 waynejo
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy of
 * this software and associated documentation files (the "Software"), to deal in
 * the Software without restriction, including without limitation the rights to
 * use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
 * the Software, and to permit persons to whom the Software is furnished to do so,
 * subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
 * FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
 * COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
 * IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
 * CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
 */

#include "BaseGifEncoder.h"

void BaseGifEncoder::qsortColorHistogram(uint32_t* imageColorHistogram, int32_t maxColor, uint32_t from, uint32_t to)
{
	if (to == from) {
		return ;
	}
	uint32_t middle = from + ((to - from) >> 1);
	uint32_t shift = maxColor << 3;
	uint32_t pivot = ((imageColorHistogram[middle]) >> shift) & 0xFF;
	uint32_t i = from;
	uint32_t k = to;
	while (i <= k) {
		while (i <= k && ((imageColorHistogram[i] >> shift) & 0xFF) < pivot) {
			++i;
		}
		while (i <= k && 1 < k && ((imageColorHistogram[k] >> shift) & 0xFF) > pivot) {
			--k;
		}
		if (i <= k) {
			uint32_t temp = imageColorHistogram[k];
			imageColorHistogram[k] = imageColorHistogram[i];
			imageColorHistogram[i] = temp;
			++i;
			--k;
		}
	}
	if (from < k && k != UINT32_MAX) {
		qsortColorHistogram(imageColorHistogram, maxColor, from, k);
	}
	if (i < to) {
		qsortColorHistogram(imageColorHistogram, maxColor, i, to);
	}
}

void BaseGifEncoder::updateColorHistogram(Cube* nextCube, Cube* maxCube, int32_t maxColor, uint32_t* imageColorHistogram)
{
	qsortColorHistogram(imageColorHistogram, maxColor, maxCube->colorHistogramFromIndex, maxCube->colorHistogramToIndex);
	uint32_t median = maxCube->colorHistogramFromIndex + ((maxCube->colorHistogramToIndex - maxCube->colorHistogramFromIndex) >> 1);
	nextCube->colorHistogramFromIndex = maxCube->colorHistogramFromIndex;
	nextCube->colorHistogramToIndex = median;

	if (GET_COLOR(imageColorHistogram[nextCube->colorHistogramFromIndex], maxColor) !=
		GET_COLOR(imageColorHistogram[maxCube->colorHistogramToIndex], maxColor)) {
			if (GET_COLOR(imageColorHistogram[nextCube->colorHistogramFromIndex], maxColor) != GET_COLOR(imageColorHistogram[nextCube->colorHistogramToIndex], maxColor)) {
				if (GET_COLOR(imageColorHistogram[median], maxColor) == GET_COLOR(imageColorHistogram[median + 1], maxColor)) {
					while (GET_COLOR(imageColorHistogram[nextCube->colorHistogramToIndex], maxColor) == GET_COLOR(imageColorHistogram[median], maxColor)) {
						--median;
					}
					nextCube->colorHistogramToIndex = median;
				}
			} else {
				while (GET_COLOR(imageColorHistogram[nextCube->colorHistogramToIndex], maxColor) == GET_COLOR(imageColorHistogram[median], maxColor)) {
					++median;
				}
				nextCube->colorHistogramToIndex = median;
			}
	}
	maxCube->colorHistogramFromIndex = maxCube->colorHistogramToIndex > median + 1 ? median + 1 : maxCube->colorHistogramToIndex;
	nextCube->cMin[maxColor] = GET_COLOR(imageColorHistogram[nextCube->colorHistogramFromIndex], maxColor);
	nextCube->cMax[maxColor] = GET_COLOR(imageColorHistogram[nextCube->colorHistogramToIndex], maxColor);
	maxCube->cMin[maxColor] = GET_COLOR(imageColorHistogram[maxCube->colorHistogramFromIndex], maxColor);
	maxCube->cMax[maxColor] = GET_COLOR(imageColorHistogram[maxCube->colorHistogramToIndex], maxColor);
}

void BaseGifEncoder::computeColorTable(uint32_t* colorHistogram, Cube* cubes, uint32_t pixelNum)
{
	uint32_t colors[COLOR_MAX][Cube::COLOR_RANGE] = {};
	uint32_t* pixels = colorHistogram;
	uint32_t* last = colorHistogram + pixelNum;

	while (last != pixels) {
		uint8_t r = (*pixels) & 0xFF;
		uint8_t g = ((*pixels) >> 8) & 0xFF;
		uint8_t b = ((*pixels) >> 16) & 0xFF;
		++colors[RED][r];
		++colors[GREEN][g];
		++colors[BLUE][b];
		++pixels;
	}

	uint32_t cubeIndex = 0;
	Cube* cube = &cubes[cubeIndex];
	for (uint32_t i = 0; i < COLOR_MAX; ++i) {
		cube->cMin[i] = 255;
		cube->cMax[i] = 0;
	}
	for (uint32_t i = 0; i < 256; ++i) {
		for (uint32_t color = 0; color < COLOR_MAX; ++color) {
			if (0 != colors[color][i]) {
				cube->cMax[color] = cube->cMax[color] < i ? i : cube->cMax[color];
				cube->cMin[color] = cube->cMin[color] > i ? i : cube->cMin[color];
			}
		}
	}
	cube->colorHistogramFromIndex = 0;
	cube->colorHistogramToIndex = pixelNum - 1;
	uint32_t comparingColorList[COLOR_MAX] = {GREEN, RED, BLUE};
	for (cubeIndex = 1; cubeIndex < 255; ++cubeIndex) {
		uint32_t maxDiff = 0;
		uint32_t maxColor = GREEN;
		Cube* maxCube = cubes;
		for (uint32_t i = 0; i < cubeIndex; ++i) {
			Cube* cube = &cubes[i];
			for (uint32_t colorIdx = 0; colorIdx < COLOR_MAX; ++colorIdx) {
				uint32_t comparingColor = comparingColorList[colorIdx];
				uint32_t comparingDiff = cube->cMax[comparingColor] - cube->cMin[comparingColor];
				if (comparingColor == lastRootColor) {
					comparingDiff = comparingDiff * 11 / 10; // multiply 110% to reduce color blinking from difference of root color.
				}

				if (comparingDiff > maxDiff) {
					maxDiff = comparingDiff;
					maxColor = comparingColor;
					maxCube = cube;
				}
			}
		}
		if (1 == cubeIndex) {
			lastRootColor = maxColor;
		}
		if (1 >= maxDiff) {
			break;
		}
		Cube* nextCube = &cubes[cubeIndex];
		for (uint32_t color = 0; color < COLOR_MAX; ++color) {
			if (color == maxColor) {
				updateColorHistogram(nextCube, maxCube, maxColor, colorHistogram);
			} else {
				nextCube->cMax[color] = maxCube->cMax[color];
				nextCube->cMin[color] = maxCube->cMin[color];
			}
		}
	}
	for (uint32_t i = 0; i < 255; ++i) {
		Cube* cube = &cubes[i];
		for (int32_t color = 0; color < COLOR_MAX; ++color) {
			qsortColorHistogram(colorHistogram, color, cube->colorHistogramFromIndex, cube->colorHistogramToIndex);
			uint32_t median = cube->colorHistogramFromIndex + ((cube->colorHistogramToIndex - cube->colorHistogramFromIndex) >> 1);
			if (median < pixelNum) {
				cube->color[color] = GET_COLOR(colorHistogram[median], color);
			}
		}
	}
}

void BaseGifEncoder::reduceColor(Cube* cubes, uint32_t cubeNum, uint32_t* pixels)
{
	if (cubeNum == 0 || width == 0 || height == 0) {
		return;
	}

	// Hoist AoS Cube::color[0..2] (44-byte stride) into L1-resident SoA arrays so
	// both ARM64 NEON and x86_64 AVX2/AVX-512 auto-vectorize the nearest-color scan.
	const bool useFastPacked = (cubeNum <= 256);
	alignas(32) int32_t palR[256];
	alignas(32) int32_t palG[256];
	alignas(32) int32_t palB[256];
	if (useFastPacked) {
		for (uint32_t i = 0; i < cubeNum; ++i) {
			palR[i] = static_cast<int32_t>(cubes[i].color[RED]);
			palG[i] = static_cast<int32_t>(cubes[i].color[GREEN]);
			palB[i] = static_cast<int32_t>(cubes[i].color[BLUE]);
		}
	}

	const int32_t ERROR_PROPAGATION_DIRECTION_NUM = 4;
	const int32_t ERROR_PROPAGATION_DIRECTION_X[] = {1, -1, 0, 1};
	const int32_t ERROR_PROPAGATION_DIRECTION_Y[] = {0, 1, 1, 1};
	const int32_t ERROR_PROPAGATION_DIRECTION_WEIGHT[] = {7, 3, 5, 1};

	uint8_t* pixelOut = (uint8_t*)pixels;
	for (uint32_t y = 0; y < height; ++y) {
		for (uint32_t x = 0; x < width; ++x) {
			const uint32_t curPixel = *pixels;
			if (0 == (curPixel >> 24)) {
				*pixelOut = 255; //l transparent color
			} else {
				const int32_t r = static_cast<int32_t>(curPixel & 0xFFu);
				const int32_t g = static_cast<int32_t>((curPixel >> 8) & 0xFFu);
				const int32_t b = static_cast<int32_t>((curPixel >> 16) & 0xFFu);

				uint32_t closestColor = 0;
				if (useFastPacked) {
					// Pack (distance << 8) | index so branchless unsigned SIMD min
					// breaks ties toward the smallest index (bit-exact with strict `<`).
					uint32_t bestPacked = 0xFFFFFFFFu;
					for (uint32_t i = 0; i < cubeNum; ++i) {
						const int32_t dR = palR[i] - r;
						const int32_t dG = palG[i] - g;
						const int32_t dB = palB[i] - b;
						const uint32_t dist = static_cast<uint32_t>(dR * dR + dG * dG + dB * dB);
						const uint32_t packed = (dist << 8) | i;
						if (packed < bestPacked) {
							bestPacked = packed;
						}
					}
					closestColor = bestPacked & 0xFFu;
				} else {
					Cube* cube = cubes;
					Cube* closestColorCube = cube;
					int32_t diffR = static_cast<int32_t>(cube->color[RED]) - r;
					int32_t diffG = static_cast<int32_t>(cube->color[GREEN]) - g;
					int32_t diffB = static_cast<int32_t>(cube->color[BLUE]) - b;
					uint32_t closestDifference = static_cast<uint32_t>(diffR * diffR + diffG * diffG + diffB * diffB);
					Cube* lastCube = cube + cubeNum;

					for (Cube* testCube = cube; testCube != lastCube; ++testCube) {
						diffR = static_cast<int32_t>(testCube->color[RED]) - r;
						diffG = static_cast<int32_t>(testCube->color[GREEN]) - g;
						diffB = static_cast<int32_t>(testCube->color[BLUE]) - b;
						uint32_t difference = static_cast<uint32_t>(diffR * diffR + diffG * diffG + diffB * diffB);

						if (difference < closestDifference) {
							closestDifference = difference;
							closestColorCube = testCube;
						}
					}

					closestColor = static_cast<uint32_t>(closestColorCube - cube);
				}

				Cube* cube = &cubes[closestColor];
				*pixelOut = static_cast<uint8_t>(closestColor);
				const int32_t diffR = r - static_cast<int32_t>(cube->color[RED]);
				const int32_t diffG = g - static_cast<int32_t>(cube->color[GREEN]);
				const int32_t diffB = b - static_cast<int32_t>(cube->color[BLUE]);
				for (int directionId = 0; directionId < ERROR_PROPAGATION_DIRECTION_NUM; ++directionId) {
					if (x + ERROR_PROPAGATION_DIRECTION_X[directionId] >= width ||
						y + ERROR_PROPAGATION_DIRECTION_Y[directionId] >= height) {
						continue;
					}
					uint32_t* pixel = pixels + (ERROR_PROPAGATION_DIRECTION_X[directionId] + ERROR_PROPAGATION_DIRECTION_Y[directionId] * static_cast<int32_t>(width));
					const int32_t weight = ERROR_PROPAGATION_DIRECTION_WEIGHT[directionId];
					const int32_t dstR = (static_cast<int32_t>((*pixel) & 0xFFu) + (diffR * weight + 8) / 16);
					const int32_t dstG = (static_cast<int32_t>(((*pixel) >> 8) & 0xFFu) + (diffG * weight + 8) / 16);
					const int32_t dstB = (static_cast<int32_t>(((*pixel) >> 16) & 0xFFu) + (diffB * weight + 8) / 16);
					const uint32_t alpha = *pixel & 0xFF000000u;
					const int32_t newR = MIN(255, MAX(0, dstR));
					const int32_t newG = MIN(255, MAX(0, dstG));
					const int32_t newB = MIN(255, MAX(0, dstB));
					*pixel = alpha | (static_cast<uint32_t>(newB) << 16) | (static_cast<uint32_t>(newG) << 8) | static_cast<uint32_t>(newR);
				}
			}
			++pixels;
			++pixelOut;
		}
	}
}
