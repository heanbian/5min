/**
 * 2×4 glance card: remain / today on the left, quick-start or pause on the right.
 * Colors match the existing 2×2 card and app brand tokens.
 */
import { FiveMinDimens, FiveMinType } from '../../common/FiveMinDimens';

const CARD_STORAGE = new LocalStorage();

@Entry(CARD_STORAGE)
@Component
struct WidgetCardWide {
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('remainText') remainText: string = '';
  @LocalStorageProp('running') running: boolean = false;
  @LocalStorageProp('paused') paused: boolean = false;
  @LocalStorageProp('brandTitle') brandTitle: string = '';
  @LocalStorageProp('countLine') countLine: string = '';
  @LocalStorageProp('remainLine') remainLine: string = '';
  @LocalStorageProp('tapScene') tapScene: string = 'toilet';
  @LocalStorageProp('startToilet') startToilet: string = '';
  @LocalStorageProp('startBrush') startBrush: string = '';
  @LocalStorageProp('startWash') startWash: string = '';
  @LocalStorageProp('pauseLabel') pauseLabel: string = '';
  @LocalStorageProp('resumeLabel') resumeLabel: string = '';
  @LocalStorageProp('timingLabel') timingLabel: string = '';

  private openApp(scene: string, start: boolean, pause: boolean): void {
    const sid = scene.length > 0 ? scene : 'toilet';
    const params: Record<string, Object> = {
      'from': 'glance',
      'scene': sid
    };
    if (start) {
      params['start'] = '1';
    }
    if (pause) {
      params['pause'] = '1';
    }
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: params
    });
  }

  @Builder
  actionChip(label: string, scene: string, start: boolean, pause: boolean, muted: boolean) {
    Text(label)
      .fontSize(FiveMinType.caption)
      .fontWeight(FontWeight.Medium)
      .fontColor('#FFFFFF')
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .textAlign(TextAlign.Center)
      .padding({
        left: FiveMinDimens.spaceTiny,
        right: FiveMinDimens.spaceTiny,
        top: FiveMinDimens.spaceXs,
        bottom: FiveMinDimens.spaceXs
      })
      .width('100%')
      .backgroundColor(muted ? '#5F6F66' : '#2F9A68')
      .borderRadius(FiveMinDimens.spaceXs)
      .onClick(() => {
        this.openApp(scene, start, pause);
      })
  }

  build() {
    Row({ space: FiveMinDimens.spaceSm }) {
      Column({ space: FiveMinDimens.spaceTiny }) {
        if (this.brandTitle.length > 0) {
          Text(this.brandTitle)
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#5F6F66')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        if ((this.running || this.paused) && this.remainLine.length > 0) {
          Text(this.remainText.length > 0 ? this.remainText : this.remainLine)
            .fontSize(FiveMinType.pageTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2F9A68')
            .width('100%')
            .maxLines(1)
          Text(this.timingLabel.length > 0 ? this.timingLabel : this.remainLine)
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#5F6F66')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else if (this.countLine.length > 0) {
          Text(this.countLine)
            .fontSize(FiveMinType.sheetTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2A24')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
        this.openApp(scene, false, false);
      })

      Column({ space: FiveMinDimens.spaceTiny }) {
        if (this.running) {
          this.actionChip(
            this.pauseLabel.length > 0 ? this.pauseLabel : '暂停',
            this.tapScene,
            false,
            true,
            true
          )
        } else if (this.paused) {
          this.actionChip(
            this.resumeLabel.length > 0 ? this.resumeLabel : '继续',
            this.tapScene,
            true,
            false,
            false
          )
        } else {
          this.actionChip(this.startToilet.length > 0 ? this.startToilet : '开始', 'toilet', true, false, false)
          this.actionChip(this.startBrush.length > 0 ? this.startBrush : '刷牙', 'brush', true, false, false)
          this.actionChip(this.startWash.length > 0 ? this.startWash : '洗手', 'washHands', true, false, false)
        }
      }
      .width('46%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding(FiveMinDimens.spaceXs)
    .backgroundColor('#EEF6F1')
    .borderRadius(FiveMinDimens.radiusCard)
  }
}
