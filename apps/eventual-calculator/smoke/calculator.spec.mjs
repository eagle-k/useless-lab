import { expect, test } from '@playwright/test';

test('reduced motion keeps a static sync highlight that clears and repeats', async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: 'reduce' });
  await page.goto('/');
  await page.getByLabel('モード').selectOption('manual');
  for (const name of ['大阪', '名古屋']) {
    const replica = page.getByRole('article').filter({
      has: page.getByRole('heading', { name, exact: true }),
    });
    const sync = replica.getByRole('button', { name: '東京から同期' });
    const background = await replica.evaluate(
      (element) => getComputedStyle(element).backgroundColor,
    );
    await sync.focus();
    // Unchanged values still provide feedback, including repeated syncs.
    for (let attempt = 0; attempt < 2; attempt++) {
      await page.keyboard.press('Enter');
      await expect(sync).toBeFocused();
      await expect(replica).toHaveCSS('background-color', 'rgb(216, 233, 219)');
      await expect(replica).toHaveCSS(
        'animation-timing-function',
        /^(step-end|steps\(1(?:, end)?\))$/,
      );
      await expect(replica).toHaveCSS('background-color', background);
    }
  }
});

test('built calculator renders and calculates a result', async ({ page }) => {
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  await page.goto('/');
  await expect(
    page.getByRole('heading', { name: '結果整合性電卓' }),
  ).toBeVisible();
  await page.getByLabel('モード').selectOption('manual');
  await page.getByLabel('左の数').fill('8');
  await page.getByLabel('右の数').fill('2');
  await page.getByRole('button', { name: '=', exact: true }).click();
  const tokyo = page
    .getByRole('article')
    .filter({ has: page.getByRole('heading', { name: '東京', exact: true }) });
  await expect(tokyo.locator('.replica-value')).toHaveText('10');
  await tokyo.getByRole('button', { name: '読み取る' }).click();
  await expect(page.locator('.result')).toHaveText('10');
  expect(errors).toEqual([]);
});

test('repeated keyboard synchronization keeps focus and restarts the flash', async ({
  page,
}) => {
  await page.goto('/');
  await page.getByLabel('モード').selectOption('manual');
  await page.getByRole('button', { name: '=', exact: true }).click();
  for (const name of ['大阪', '名古屋']) {
    const replica = page.getByRole('article').filter({
      has: page.getByRole('heading', { name, exact: true }),
    });
    const sync = replica.getByRole('button', { name: '東京から同期' });
    await sync.focus();
    let previousAnimation = 'none';
    for (let attempt = 0; attempt < 3; attempt++) {
      await page.keyboard.press('Enter');
      await expect(sync).toBeFocused();
      const animation = await replica.evaluate(
        (element) => getComputedStyle(element).animationName,
      );
      expect(animation).not.toBe('none');
      expect(animation).not.toBe(previousAnimation);
      previousAnimation = animation;
      // Check the next sync can restart even after the previous flash ends.
      await expect
        .poll(() =>
          replica.evaluate((element) => element.getAnimations().length),
        )
        .toBe(0);
    }
  }
});
