import { expect, test } from '@playwright/test';

test('a small task runs to 100% and draws its history', async ({ page }) => {
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  await page.goto('/');
  await expect(
    page.getByRole('heading', { name: 'コラッツプログレスバー' }),
  ).toBeVisible();
  await page.getByLabel('実行速度').selectOption('blazing');
  await page.getByLabel('タスクの大きさ（1以上の整数）').fill('27');
  await page.getByRole('button', { name: '開始' }).click();
  const bar = page.getByRole('progressbar');
  await expect(bar).toHaveAttribute('aria-valuetext', '100%', {
    timeout: 10_000,
  });
  await expect(page.getByRole('status')).toContainText('111ステップ');
  const points = await page.locator('polyline.series').getAttribute('points');
  expect(points.split(' ')).toHaveLength(112);
  expect(errors).toEqual([]);
});

test('pausing stops the bar and rejects bad sizes politely', async ({
  page,
}) => {
  await page.goto('/');
  await page.getByLabel('タスクの大きさ（1以上の整数）').fill('0');
  await page.getByRole('button', { name: '開始' }).click();
  await expect(page.getByRole('status')).toContainText('1以上の整数');
  await page.getByRole('button', { name: '97', exact: true }).click();
  await page.getByRole('button', { name: '一時停止' }).click();
  const value = await page
    .getByRole('progressbar')
    .getAttribute('aria-valuenow');
  await page.waitForTimeout(600);
  await expect(page.getByRole('progressbar')).toHaveAttribute(
    'aria-valuenow',
    value,
  );
  await expect(page.getByRole('button', { name: '再開' })).toBeVisible();
});
