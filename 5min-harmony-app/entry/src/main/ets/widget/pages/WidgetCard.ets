/**
 * 2×2 glance card: today / streak / remain + quick-start common scenes
 * (toilet / brush / washHands) or pause while running.
 * Colors aligned with app.color.* brand tokens (widget cannot use $r in all runtimes).
 */
import { FiveMinDimens, FiveMinType } from '../../common/FiveMinDimens';

const CARD_STORAGE = new LocalStorage();

@Entry(CARD_STORAGE)
@Component
struct WidgetCard {
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('streakDays') streakDays: number = 0;
  @LocalStorageProp('remainText') remainText: string = '';
  @LocalStorageProp('running') running: boolean = false;
  @LocalStorageProp('paused') paused: boolean = false;
  @LocalStorageProp('brandTitle') brandTitle: string = '';
  @LocalStorageProp('countLine') countLine: string = '';
  @LocalStorageProp('streakLine') streakLine: string = '';
  @LocalStorageProp('remainLine') remainLine: string = '';
  @LocalStorageProp('tapOpen') tapOpen: string = '';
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

  build() {
    Column({ space: FiveMinDimens.spaceTiny }) {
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

        if (this.countLine.length > 0) {
          Text(this.countLine)
            .fontSize(FiveMinType.sheetTitle)
            .fontWeight(FontWeight.Medium)
            .fontColor('#1F2A24')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }

        if ((this.running || this.paused) && this.remainLine.length > 0) {
          Text(this.remainLine)
            .fontSize(FiveMinType.section)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2F9A68')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        } else if (this.streakLine.length > 0) {
          Text(this.streakLine)
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#2F9A68')
            .width('100%')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
        this.openApp(scene, false, false);
      })

      if (this.running) {
        Text(this.pauseLabel.length > 0 ? this.pauseLabel : '暂停')
          .fontSize(FiveMinType.caption)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: FiveMinDimens.spaceXs, bottom: FiveMinDimens.spaceXs })
          .backgroundColor('#5F6F66')
          .borderRadius(FiveMinDimens.spaceXs)
          .onClick(() => {
            const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
            this.openApp(scene, false, true);
          })
      } else if (this.paused) {
        Text(this.resumeLabel.length > 0 ? this.resumeLabel : '继续')
          .fontSize(FiveMinType.caption)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: FiveMinDimens.spaceXs, bottom: FiveMinDimens.spaceXs })
          .backgroundColor('#2F9A68')
          .borderRadius(FiveMinDimens.spaceXs)
          .onClick(() => {
            const scene = this.tapScene.length > 0 ? this.tapScene : 'toilet';
            this.openApp(scene, true, false);
          })
      } else {
        Row({ space: FiveMinDimens.spaceTiny }) {
          Text(this.startToilet.length > 0 ? this.startToilet : '开始')
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceTiny })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(FiveMinDimens.spaceXs)
            .onClick(() => {
              this.openApp('toilet', true, false);
            })
          Text(this.startBrush.length > 0 ? this.startBrush : '刷牙')
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceTiny })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(FiveMinDimens.spaceXs)
            .onClick(() => {
              this.openApp('brush', true, false);
            })
          Text(this.startWash.length > 0 ? this.startWash : '洗手')
            .fontSize(FiveMinType.caption)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .padding({ left: FiveMinDimens.spaceTiny, right: FiveMinDimens.spaceTiny, top: FiveMinDimens.spaceTiny, bottom: FiveMinDimens.spaceTiny })
            .layoutWeight(1)
            .backgroundColor('#2F9A68')
            .borderRadius(FiveMinDimens.spaceXs)
            .onClick(() => {
              this.openApp('washHands', true, false);
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding(FiveMinDimens.spaceXs)
    .justifyContent(FlexAlign.SpaceBetween)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor('#EEF6F1')
    .borderRadius(FiveMinDimens.radiusCard)
  }
}
